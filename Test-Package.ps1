# Non-installing MSI validation and isolated startup tests.
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$exe='Wooting-NKRO-Switch.exe'
$path=Join-Path $PSScriptRoot $exe
$version=[Diagnostics.FileVersionInfo]::GetVersionInfo($path).ProductVersion
$out=Join-Path $PSScriptRoot 'dist'
$msi=Join-Path $out "Wooting-NKRO-Switch-$version-x64.msi"
$sha=(Get-FileHash -LiteralPath $msi).Hash
if ((Get-Content -LiteralPath (Join-Path $out 'SHA256SUMS.txt') -Raw).Trim() -ne ($sha+'  '+[IO.Path]::GetFileName($msi))) {throw 'MSI hash mismatch'}
$i=New-Object -ComObject WindowsInstaller.Installer
$i.UILevel=2
$s=$i.OpenPackage($msi,1)
foreach ($action in 'FindRelatedProducts','LaunchConditions','CostInitialize','FileCost','CostFinalize','SetLocation'){
    if ($s.DoAction($action) -ne 1){throw "Action failed: $action"}
}
$folder=Join-Path ($s.Property('LocalAppDataFolder')) 'NKRO'
if ($s.Property('AppDir').TrimEnd('\') -ne $folder -or $s.Property('ARPINSTALLLOCATION').TrimEnd('\') -ne $folder) {throw 'Wrong user directory'}
if ($s.ComponentRequestState('Application') -ne 3) {throw 'Application not selected'}
if ($s.Property('ALLUSERS')){throw 'Unexpected machine-wide install'}
$number=$s.Property('ProductVersion')
if ("$number-beta" -ne $version){throw 'Package version mismatch'}
if ($s.Property('UpgradeCode') -ne '{6DD63046-C15C-4B10-B4F6-F1C080CC7A45}' -or
    $s.Property('ProductCode') -eq '{4755BD6A-6D1F-42D0-BF1F-4373D40B1CCF}') {throw 'Upgrade identity mismatch'}
$db=$i.OpenDatabase($msi,0)
function Get-Row([string]$table,[string]$filter='') {
    $view=$db.OpenView('SELECT * FROM `'+$table+'`'+$filter)
    $null=$view.Execute()
    $row=$view.Fetch()
    if (!$row -or $view.Fetch()) {throw "Expected one row in $table $filter"}
    $null=$view.Close()
    return ,$row
}
foreach ($t in 'Media','Component','Feature','FeatureComponents','Registry'){ $null=Get-Row $t }
$f=Get-Row 'File'
if ($f.StringData(1) -ne $exe -or $f.IntegerData(4) -ne (Get-Item -LiteralPath $path).Length -or
    $f.StringData(5) -ne "$number.0") {throw 'Application payload mismatch'}
$shortcut=Get-Row 'Shortcut'
if ($shortcut.StringData(2) -ne 'ProgramMenuFolder' -or $shortcut.StringData(5) -ne "[#$exe]" -or
    $shortcut.StringData(6)) {throw 'Expected just a Start menu shortcut'}
$bin=Get-Row 'Binary'
if ($bin.StringData(1) -ne 'StartupTool' -or $bin.DataSize(2) -lt 4096) {throw 'Missing embedded startup helper'}
$older=Get-Row 'Upgrade' " WHERE ``ActionProperty``='OLDPRODUCTS'"
$newer=Get-Row 'Upgrade' " WHERE ``ActionProperty``='NEWERPRODUCTS'"
if ($older.StringData(1) -ne $s.Property('UpgradeCode') -or $newer.StringData(1) -ne $s.Property('UpgradeCode') -or
    $older.StringData(3) -ne $number -or $older.IntegerData(5) -ne 256 -or
    $newer.StringData(2) -ne $number -or $newer.IntegerData(5) -ne 258) {throw 'Older-version removal or downgrade protection missing'}
$condition=@{}
foreach ($a in 'ReconcileStartup','RemoveStartup') {
    $action=Get-Row 'CustomAction' " WHERE ``Action``='$a'"
    $arg=if($a -eq 'ReconcileStartup'){'install'}else{'remove'}
    if ($action.IntegerData(2) -ne 1538 -or $action.StringData(3) -ne 'StartupTool' -or $action.StringData(4) -ne $arg) {throw "Wrong commit action $a"}
    $step=Get-Row 'InstallExecuteSequence' " WHERE ``Action``='$a'"
    if ($step.IntegerData(3) -le 6400 -or $step.IntegerData(3) -ge 6600){throw 'Wrong commit scheduling'}
    $condition[$a]=$step.StringData(2)
}
function Assert-Plan([int]$enable,[int]$remove) {
    if ($s.EvaluateCondition($condition.ReconcileStartup) -ne $enable -or
        $s.EvaluateCondition($condition.RemoveStartup) -ne $remove){throw 'Unexpected startup maintenance plan'}
}
Assert-Plan 1 0
$s.Property('REINSTALL')='ALL'
Assert-Plan 1 0
$s.Property('REINSTALL')=''
$s.Property('REMOVE')='ALL'
Assert-Plan 0 1
$s.Property('UPGRADINGPRODUCTCODE')=$s.Property('ProductCode')
Assert-Plan 0 0
$assembly=[Reflection.Assembly]::Load([IO.File]::ReadAllBytes($path))
Add-Type -AssemblyName System.Drawing
foreach ($n in 'Switch.On.ico','Switch.ico','Switch.Unknown.ico'){
    $stream=$assembly.GetManifestResourceStream($n)
    $icon=[System.Drawing.Icon]::new($stream,16,16)
    if ($icon.Width -ne 16){throw "Unexpected tray size: $n"}
    $icon.Dispose()
    $stream.Dispose()
}
$tests=Join-Path $out 'MigrationTests.exe'
& "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /codepage:65001 /platform:x64 /warnaserror+ "/out:$tests" (Join-Path $PSScriptRoot 'Startup.cs') (Join-Path $PSScriptRoot 'Test-Startup.cs')
if ($LASTEXITCODE -ne 0) {throw 'Startup test build failed'}
& $tests
if ($LASTEXITCODE -ne 0) {throw 'Startup tests failed'}
Write-Output "Validated per-user MSI, major upgrade, repair and removal plans, shortcut and tray icons. SHA256 $sha"
