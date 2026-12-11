# Read-only validation. The MSI is opened without installing or starting the app.
$ErrorActionPreference='Stop'
$exe='Wooting-NKRO-Switch.exe'
$out=Join-Path $PSScriptRoot 'dist'
$msi=Join-Path $out 'Wooting-NKRO-Switch-2.1.1-beta-x64.msi'
$sha=(Get-FileHash -LiteralPath $msi).Hash
if ((Get-Content (Join-Path $out 'SHA256SUMS.txt')) -ne ($sha+'  '+[IO.Path]::GetFileName($msi))) {throw 'MSI hash mismatch'}
$i=New-Object -ComObject WindowsInstaller.Installer
$i.UILevel=2
$s=$i.OpenPackage($msi,1)
foreach ($action in 'FindRelatedProducts','AppSearch','LaunchConditions','CostInitialize','FileCost','CostFinalize','SetExpected','SetLocation'){
    if ($s.DoAction($action) -ne 1){throw "Action failed: $action"}
}
$folder=Join-Path ($s.Property('LocalAppDataFolder')) 'NKRO'
if ($s.Property('APPDIR').TrimEnd('\') -ne $folder) {throw 'Wrong user directory'}
if ($s.Property('ExpectedStartup') -ne ('"'+(Join-Path $folder $exe)+'" /tray')){throw 'Wrong startup value'}
if ($s.ComponentRequestState('Application') -ne 3) {throw 'Application not selected'}
if ($s.Property('ALLUSERS')){throw 'Unexpected machine-wide install'}
if ($s.Property('ProductVersion') -ne '2.1.1'){throw 'Package version mismatch'}
$db=$i.OpenDatabase($msi,0)
foreach ($t in 'File','Media','Component','Shortcut','Feature','FeatureComponents','Upgrade','Control','Dialog','ControlEvent','Registry','InstallExecuteSequence','InstallUISequence'){
    $view=$db.OpenView('SELECT * FROM `'+$t+'`')
    $view.Execute()
    if (!$view.Fetch()){throw "Empty table: $t"}
    if ($t -eq 'File' -and $view.Fetch()){throw 'Unexpected additional payload'}
    $view.Close()
}
$path=Join-Path $PSScriptRoot $exe
$assembly=[Reflection.Assembly]::Load([IO.File]::ReadAllBytes($path))
Add-Type -AssemblyName System.Drawing
foreach ($n in 'Switch.On.ico','Switch.ico','Switch.Unknown.ico'){
    $stream=$assembly.GetManifestResourceStream($n)
    $icon=[System.Drawing.Icon]::new($stream,16,16)
    if ($icon.Width -ne 16){throw "Unexpected tray size: $n"}
    $icon.Dispose()
    $stream.Dispose()
}
Write-Output "Validated per-user MSI, tables, application selection, shortcut target and tray icons. SHA256 $sha"
