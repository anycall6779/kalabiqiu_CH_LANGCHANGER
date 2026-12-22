[CmdletBinding()]
param([string]$GameRoot = '')
$ErrorActionPreference = 'Stop'
try {
    & (Join-Path $PSScriptRoot 'install_patch.ps1') -GameRoot $GameRoot
    Write-Host '한글 패치가 완료되었습니다.' -ForegroundColor Green
    exit 0
} catch {
    $detail = $_.Exception.Message
    $message = '패치를 완료하지 못했습니다.' + "`r`n`r`n" + $detail
    if ($detail -match 'Game or ACE is running') {
        $message = "게임이 실행 중입니다.`r`n게임을 완전히 종료한 다음 run.bat을 다시 눌러 주세요."
    } elseif ($detail -match 'No prepared localization') {
        $message = "현재 게임 버전과 패치 버전이 다릅니다.`r`n이 패치는 863494 버전용입니다. 게임 파일은 변경하지 않았습니다."
    } elseif ($detail -match 'selection cancelled') {
        Write-Host '취소했습니다. 게임 파일은 변경하지 않았습니다.'
        exit 1
    }
    Write-Host $message -ForegroundColor Yellow
    Add-Type -AssemblyName System.Windows.Forms
    [Windows.Forms.MessageBox]::Show($message,'한국어 패치 안내') | Out-Null
    exit 1
}
