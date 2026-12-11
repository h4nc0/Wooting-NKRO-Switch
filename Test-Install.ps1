# Mutating test. Only run in a disposable Windows test account with no existing install.
[CmdletBinding()]
param([switch]$DisposableAccount)
$ErrorActionPreference='Stop'
if (!$DisposableAccount) {throw 'Read TESTING.md first. Use -DisposableAccount in a clean test account only.'}
$name='Wooting NKRO Switch'
$dir=Join-Path $env:LOCALAPPDATA 'NKRO'
$path=Join-Path $dir 'Wooting-NKRO-Switch.exe'
$link=Join-Path ([Environment]::GetFolderPath('Programs')) "$name.lnk"
$run='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$msi=Join-Path $PSScriptRoot 'dist\Wooting-NKRO-Switch-2.1.1-beta-x64.msi'
function Get-StartupEntry {
    if(Test-Path -LiteralPath $run){return (Get-Item -LiteralPath $run).GetValue($name)}
}
if ((Test-Path $dir) -or (Test-Path $link) -or ($null -ne (Get-StartupEntry))) {throw 'Use a clean test account'}
function Invoke-Setup([string]$mode) {
    $log=Join-Path $PSScriptRoot "dist\$mode.log"
    $argsLine='/'+$mode+' "'+$msi+'" /qn /norestart /L*v "'+$log+'"'
    $proc=Start-Process -FilePath "$env:SystemRoot\System32\msiexec.exe" -ArgumentList $argsLine -WindowStyle Hidden -Wait -PassThru
    if ($proc.ExitCode -ne 0) {
        Select-String -LiteralPath $log -Pattern 'Return value 3|Error [0-9]{4}' -Context 5,1
        throw "MSI $mode failed: $($proc.ExitCode)"
    }
}
Invoke-Setup i
try {
    if((Get-FileHash $path).Hash -ne (Get-FileHash (Join-Path $PSScriptRoot 'Wooting-NKRO-Switch.exe')).Hash){throw 'Installed hash mismatch'}
    if(!(Test-Path $link) -or (New-Object -ComObject WScript.Shell).CreateShortcut($link).TargetPath -ne $path){throw 'Wrong shortcut'}
    if($null -ne (Get-StartupEntry)){throw 'Startup should be off by default'}
    if(!(Test-Path $run)){$null=New-Item -Path $run -Force}
    Set-ItemProperty -LiteralPath $run -Name $name -Value ('"'+$path+'" /tray')
    Set-Content -Path (Join-Path $dir 'unrelated.txt') -Value 'keep'
} finally { Invoke-Setup x }
if((Test-Path $path) -or (Test-Path $link) -or ($null -ne (Get-StartupEntry))){throw 'Uninstall left app files or sign-in entry'}
if(!(Test-Path (Join-Path $dir 'unrelated.txt'))){throw 'Unrelated file removed'}
Remove-Item -LiteralPath (Join-Path $dir 'unrelated.txt')
Write-Output 'Install, application hash, shortcut, startup cleanup and uninstall passed.'
