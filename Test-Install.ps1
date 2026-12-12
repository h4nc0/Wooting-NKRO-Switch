# Mutating tests for a DISPOSABLE Windows account, never for a user's desktop.
[CmdletBinding()]
param([switch]$DisposableAccount)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
if (!$DisposableAccount) {throw 'Read TESTING.md. Use -DisposableAccount only on a clean disposable Windows VM.'}
$name='Wooting NKRO Switch'
$exe='Wooting-NKRO-Switch.exe'
$dir=Join-Path $env:LOCALAPPDATA 'NKRO'
$path=Join-Path $dir $exe
$link=Join-Path ([Environment]::GetFolderPath('Programs')) "$name.lnk"
$startup=[Environment]::GetFolderPath('Startup','DoNotVerify')
$tray=Join-Path $startup "$name.lnk"
$run='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$marker='HKCU:\Software\Wooting-NKRO-Switch'
$calibration=Join-Path $env:LOCALAPPDATA 'Wooting-NKRO-Switch\v2'
$version=[Diagnostics.FileVersionInfo]::GetVersionInfo((Join-Path $PSScriptRoot $exe)).ProductVersion
$out=Join-Path $PSScriptRoot 'dist'
$msi=Join-Path $out "Wooting-NKRO-Switch-$version-x64.msi"
$installer=New-Object -ComObject WindowsInstaller.Installer
$oldId='{4755BD6A-6D1F-42D0-BF1F-4373D40B1CCF}'
$fixtureId=[guid]::NewGuid().ToString('B').ToUpperInvariant()
function Get-StartupEntry {
    if(Test-Path -LiteralPath $run){return (Get-Item -LiteralPath $run).GetValue($name)}
}
foreach ($test in $dir,$link,$tray,$marker,$calibration) {
    if (Test-Path -LiteralPath $test) {throw 'Existing app data. Use a clean test account.'}
}
if ($null -ne (Get-StartupEntry) -or $installer.ProductState($oldId) -eq 5) {throw 'Use a clean test account.'}
$work=Join-Path $out ([guid]::NewGuid().ToString('N'))
$null=New-Item -Path $work -ItemType Directory
$old=Join-Path $work 'Wooting-NKRO-Switch-2.1.1-beta-x64.msi'
$fixture=Join-Path $work 'intermediate-test-only.msi'
$legacy='https://github.com/h4nc0/Wooting-NKRO-Switch/releases/download/v2.1.1-beta/Wooting-NKRO-Switch-2.1.1-beta-x64.msi'
Invoke-WebRequest -Uri $legacy -OutFile $old -UseBasicParsing
if ((Get-FileHash -LiteralPath $old).Hash -ne '3aaea6ec646201ea830e24acf5f9b4cccd78a1b9125e647cf828056c2817c6a3') {throw 'Unexpected 2.1.1 installer'}

# Exercise two successive major upgrades with different ProductCodes. Only
# the fixture has a synthetic version. Never distribute or upload it.
function New-IntermediatePackage {
    Copy-Item -LiteralPath $msi -Destination $fixture
    $db=$installer.OpenDatabase($fixture,1)
    $summary=$db.SummaryInformation(1)
    $summary.Property(9)=[guid]::NewGuid().ToString('B').ToUpperInvariant()
    $summary.Persist()
    $null=[Runtime.InteropServices.Marshal]::FinalReleaseComObject($summary)
    foreach ($sql in @(
        "UPDATE Property SET Value='$fixtureId' WHERE Property='ProductCode'",
        "UPDATE Property SET Value='2.1.3' WHERE Property='ProductVersion'",
        "UPDATE Registry SET Value='2.1.3' WHERE Registry='InstalledVersion'",
        'DELETE FROM Upgrade',
        "INSERT INTO Upgrade (UpgradeCode,VersionMin,VersionMax,Attributes,ActionProperty) VALUES ('{6DD63046-C15C-4B10-B4F6-F1C080CC7A45}','0.0.0','2.1.3',256,'OLDPRODUCTS')",
        "INSERT INTO Upgrade (UpgradeCode,VersionMin,Attributes,ActionProperty) VALUES ('{6DD63046-C15C-4B10-B4F6-F1C080CC7A45}','2.1.3',258,'NEWERPRODUCTS')"
    )) {
        $view=$db.OpenView($sql)
        $null=$view.Execute()
        $null=$view.Close()
        $null=[Runtime.InteropServices.Marshal]::FinalReleaseComObject($view)
    }
    $db.Commit()
    $null=[Runtime.InteropServices.Marshal]::FinalReleaseComObject($db)
}
New-IntermediatePackage
$sequence=0
function Invoke-Setup([string]$mode,[string]$package=$msi) {
    $script:sequence++
    $log=Join-Path $work "$script:sequence-$mode.log"
    $argsLine='/'+$mode+' "'+$package+'" /qn /norestart /L*v "'+$log+'"'
    $proc=Start-Process -FilePath "$env:SystemRoot\System32\msiexec.exe" -ArgumentList $argsLine -WindowStyle Hidden -Wait -PassThru
    if ($proc.ExitCode -ne 0) {
        Select-String -LiteralPath $log -Pattern 'Return value 3|Error [0-9]{4}' -Context 5,1
        throw "MSI $mode failed at step $script:sequence with code $($proc.ExitCode)"
    }
}
function New-TrayShortcut([string]$target) {
    $sc=(New-Object -ComObject WScript.Shell).CreateShortcut($tray)
    $sc.TargetPath=$target
    $sc.Arguments='/tray'
    $sc.Save()
}
function Assert-Off {
    if ((Test-Path -LiteralPath $tray) -or ($null -ne (Get-StartupEntry))) {throw 'Unexpected startup entry'}
}
function Assert-Shortcut {
    if (!(Test-Path -LiteralPath $tray) -or ($null -ne (Get-StartupEntry))) {throw 'Expected only a Startup shortcut'}
    $sc=(New-Object -ComObject WScript.Shell).CreateShortcut($tray)
    if ($sc.TargetPath -ne $path -or $sc.Arguments -cne '/tray') {throw 'Invalid startup target'}
}
function Assert-Current {
    if ((Get-FileHash -LiteralPath $path).Hash -ne (Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $exe)).Hash){throw 'Installed hash mismatch'}
    if (!(Test-Path -LiteralPath $link) -or (New-Object -ComObject WScript.Shell).CreateShortcut($link).TargetPath -ne $path){throw 'Wrong Start menu shortcut'}
    if ($installer.ProductState($oldId) -eq 5 -or $installer.ProductState($fixtureId) -eq 5){throw 'Old product is still installed'}
    if ((Get-ItemPropertyValue -LiteralPath $marker -Name 'InstalledVersion') -ne $version.Split('-')[0]) {throw 'Wrong installed version'}
}
function Assert-Removed {
    if ((Test-Path -LiteralPath $path) -or (Test-Path -LiteralPath $link)) {throw 'Application survived uninstall'}
    Assert-Off
}
$null=New-Item -ItemType Directory -Path $startup -Force
$null=New-Item -ItemType Directory -Path $calibration
$proof=Join-Path $calibration 'sentinel.txt'
Set-Content -LiteralPath $proof -Value 'keep'
if (!(Test-Path -LiteralPath $run)) {$null=New-Item -Path $run -Force}

# Fresh installation, repair while off, final uninstall with a Run entry.
Invoke-Setup i
Assert-Current
Assert-Off
Invoke-Setup fa
Assert-Off
Set-ItemProperty -LiteralPath $run -Name $name -Value ('"'+$path+'" /tray')
Invoke-Setup x
Assert-Removed

# Direct upgrade from the real 2.1.1 MSI. Keep a good shortcut byte for byte.
Invoke-Setup i $old
New-TrayShortcut $path
$hash=(Get-FileHash -LiteralPath $tray).Hash
$foreign=Join-Path $work $exe
$otherCommand='"'+$foreign+'" /tray'
Set-ItemProperty -LiteralPath $run -Name $name -Value $otherCommand
Invoke-Setup i
Assert-Current
Assert-Shortcut
Invoke-Setup fa
Assert-Shortcut
if ((Get-FileHash -LiteralPath $tray).Hash -ne $hash) {throw 'Existing shortcut was rewritten'}
Invoke-Setup x
Assert-Removed

# Old registry-only opt-in, two major upgrades, opt-out, repair, removal.
Invoke-Setup i $old
Set-ItemProperty -LiteralPath $run -Name $name -Value ('"'+$path+'" /tray')
Invoke-Setup i $fixture
Assert-Shortcut
$hash=(Get-FileHash -LiteralPath $tray).Hash
Invoke-Setup i
Assert-Current
Assert-Shortcut
if ((Get-FileHash -LiteralPath $tray).Hash -ne $hash) {throw 'Upgrade reset startup'}
Remove-Item -LiteralPath $tray
Invoke-Setup fa
Assert-Off
Invoke-Setup x
Assert-Removed

# An upgrade with no registered launcher must leave startup off.
Invoke-Setup i $old
Invoke-Setup i
Assert-Current
Assert-Off
Invoke-Setup x
Assert-Removed

# Even a same-named live portable executable is outside this installation.
Set-Content -LiteralPath $foreign -Value 'inert fixture'
New-TrayShortcut $foreign
Set-ItemProperty -LiteralPath $run -Name $name -Value $otherCommand
Invoke-Setup i
Assert-Current
$sentinel=Join-Path $dir 'unrelated.txt'
Set-Content -LiteralPath $sentinel -Value 'keep'
Invoke-Setup x
if ((Get-StartupEntry) -cne $otherCommand -or !(Test-Path -LiteralPath $tray) -or
    (New-Object -ComObject WScript.Shell).CreateShortcut($tray).TargetPath -ne $foreign) {throw 'Foreign registration was modified'}
if ((Get-Content -LiteralPath $sentinel) -ne 'keep' -or (Get-Content -LiteralPath $proof) -ne 'keep') {throw 'User data was modified'}
Remove-ItemProperty -LiteralPath $run -Name $name
Remove-Item -LiteralPath $tray,$proof,$sentinel,$foreign
Assert-Removed
Write-Output 'Clean install, 2.1.1 upgrade, consecutive upgrades, repair, opt-out, unrelated files and final removal passed.'
