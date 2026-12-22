[CmdletBinding()]
param([string]$GameRoot='', [ValidateSet('Install','Remove')][string]$Action='Install', [switch]$ElevatedRetry)
$ErrorActionPreference='Stop'
$logDir=Join-Path ([IO.Path]::GetTempPath()) 'CalabiyauKoreanPatch'
$logPath=Join-Path $logDir ('patch_'+(Get-Date -Format yyyyMMdd_HHmmss)+'_'+$PID+'.log')
$transcribing=$false
try {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    Start-Transcript -Path $logPath -ErrorAction Stop | Out-Null
    $transcribing=$true
} catch { }
try {
    if($PSVersionTable.PSVersion.Major -lt 5){throw 'Windows PowerShell 5.1 or later is required.'}
    Write-Host ('Windows: '+[Environment]::OSVersion.VersionString+'; PowerShell: '+$PSVersionTable.PSVersion+'; 64bit: '+[Environment]::Is64BitProcess)
    . (Join-Path $PSScriptRoot 'patch_common.ps1')
    $GameRoot=Resolve-GameRoot $GameRoot
    $script=if($Action -eq 'Install'){'install_patch.ps1'}else{'remove_patch.ps1'}
    & (Join-Path $PSScriptRoot $script) -GameRoot $GameRoot
    Write-Host '작업이 완료되었습니다.' -ForegroundColor Green
    exit 0
} catch {
    $detail=$_.Exception.Message
    $permission=$false;$e=$_.Exception
    while($e){if($e -is [UnauthorizedAccessException]){$permission=$true};$e=$e.InnerException}
    if($permission -and !$ElevatedRetry){
        try {
            Write-Host '게임 폴더 쓰기 권한이 필요합니다. Windows 권한 요청에서 예를 눌러 주세요.'
            $exe=Join-Path $PSHOME 'powershell.exe'
            $arguments='-STA -NoProfile -ExecutionPolicy Bypass -File "'+$PSCommandPath+'" -GameRoot "'+$GameRoot+'" -Action '+$Action+' -ElevatedRetry'
            $child=Start-Process -FilePath $exe -ArgumentList $arguments -Verb RunAs -WindowStyle Hidden -Wait -PassThru
            exit $child.ExitCode
        } catch { $detail='관리자 권한 요청이 취소되었거나 실패했습니다. run.bat을 마우스 오른쪽 클릭해 관리자 권한으로 실행해 주세요.' }
    }
    $message='작업을 완료하지 못했습니다.'+"`r`n`r`n"+$detail
    if($detail -match 'Game or ACE is running'){$message="게임을 완전히 종료한 뒤 다시 실행해 주세요."}
    elseif($detail -match 'No prepared localization'){$message="게임 버전이 패치 대상과 다릅니다. 이 패치는 863494용입니다. 다른 게임 버전에 강제로 설치하지 않았습니다."}
    elseif($detail -match 'selection cancelled'){Write-Host '취소했습니다.';exit 1}
    $message+="`r`n`r`n오류 기록: "+$logPath
    Write-Host $message -ForegroundColor Yellow
    try{Add-Type -AssemblyName System.Windows.Forms;[Windows.Forms.MessageBox]::Show($message,'한국어 패치 안내')|Out-Null}catch{ }
    exit 1
} finally {
    if($transcribing){try{Stop-Transcript|Out-Null}catch{ }}
}
