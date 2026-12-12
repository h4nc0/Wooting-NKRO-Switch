# Run with 64-bit Windows PowerShell 5.1 or PowerShell 7.
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$title = 'Wooting NKRO Switch'
$exe = 'Wooting-NKRO-Switch.exe'
$source = Join-Path $PSScriptRoot $exe
$hash = '5AF53D3DB400091AC48AD79F3B712D543753F61BA5BDE5262950E61B41F91A99'
if ((Get-FileHash -LiteralPath $source).Hash -ne $hash) { throw 'Unexpected application binary.' }
$info = [Diagnostics.FileVersionInfo]::GetVersionInfo($source)
$version = '{0}.{1}.{2}' -f $info.FileMajorPart,$info.FileMinorPart,$info.FileBuildPart
if ($info.FilePrivatePart -or $info.ProductVersion -ne "$version-beta" -or
    $info.FileMajorPart -gt 255 -or $info.FileMinorPart -gt 255 -or [version]$version -le [version]'2.1.1') {
    throw 'Expected a newer three-part MSI version in the pinned beta.'
}
# Private ID range. Pack the three numeric version fields into the final
# 48 bits. Rebuilding one version retains the same product identity.
$product = '{CD9A4610-87BD-8BF7-AC33-' + ('{0:X4}{1:X4}{2:X4}' -f
    $info.FileMajorPart,$info.FileMinorPart,$info.FileBuildPart) + '}'
$out = Join-Path $PSScriptRoot 'dist'
$null = New-Item -ItemType Directory -Force -Path $out
$work = Join-Path $out ([guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $work
$cab = Join-Path $work 'app.cab'
$package = "Wooting-NKRO-Switch-$version-beta-x64.msi"
$msi = Join-Path $work $package
$helper = Join-Path $work 'StartupMaintenance.exe'
$csc = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $csc /nologo /platform:x64 /codepage:65001 /optimize+ /warnaserror+ /target:winexe /define:INSTALLER "/out:$helper" (Join-Path $PSScriptRoot 'Startup.cs')
if ($LASTEXITCODE -ne 0) { throw 'Startup maintenance build failed.' }
# Cabinet member name matches the File table primary key.
Push-Location $PSScriptRoot
try {
    & "$env:SystemRoot\System32\makecab.exe" /D CompressionType=MSZIP $exe $cab | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Cabinet creation failed.' }
} finally { Pop-Location }
$engine = New-Object -ComObject WindowsInstaller.Installer
$db = $engine.OpenDatabase($msi,3)
$summary = $db.SummaryInformation(16)
$summary.Property(1) = [int16]1252
$summary.Property(2) = 'Installation Database'
$summary.Property(3) = "$title $version beta"
$summary.Property(4) = 'NKRO Switch contributors'
$summary.Property(7) = 'x64;1033'
$summary.Property(9) = [guid]::NewGuid().ToString('B').ToUpperInvariant()
$summary.Property(14) = 500
$summary.Property(15) = 10 # Compressed files, per-user installation without elevation
$summary.Property(18) = 'NKRO Switch package builder'
$summary.Property(19) = 2
$summary.Persist()
$null = [Runtime.InteropServices.Marshal]::FinalReleaseComObject($summary)

function New-MsiTable([string]$name, [string]$definition, [string]$keys) {
    $names = @()
    $columns = foreach ($field in $definition.Split(',')) {
        $parts=$field.Trim().Split(' ',2)
        $names += ('`'+$parts[0]+'`')
        '`'+$parts[0]+'` '+$parts[1]
    }
    $pk = ($keys.Split(',') | ForEach-Object { '`'+$_+'`' }) -join ','
    $view=$db.OpenView('CREATE TABLE `'+$name+'` ('+($columns -join ',')+' PRIMARY KEY '+$pk+')')
    $view.Execute()
    $view.Close()
    $script:insert[$name] = 'INSERT INTO `'+$name+'` ('+($names -join ',')+') VALUES ('+((@('?')*$names.Length) -join ',')+')'
}
function Add-MsiRow([string]$table, [object[]]$values) {
    $record=$engine.CreateRecord($values.Length)
    for($i=0;$i -lt $values.Length;$i++){
        $v=$values[$i]
        if ($null -eq $v){continue}
        if ($v -is [int]) { $record.IntegerData($i+1)=$v }
        else { $record.StringData($i+1)=[string]$v }
    }
    try {
        $view=$db.OpenView($insert[$table])
        $view.Execute($record)
        $view.Close()
    } catch { throw "Failed in $table ($($values[0])) - $_" }
}
$insert=@{}
New-MsiTable Property 'Property CHAR(72) NOT NULL,Value CHAR(0) NOT NULL LOCALIZABLE' Property
# Keep UpgradeCode stable. Use a new ProductCode and higher version for a major upgrade.
$props = [ordered]@{
    ProductName=$title; ProductVersion=$version; ProductLanguage='1033'
    ProductCode=$product
    UpgradeCode='{6DD63046-C15C-4B10-B4F6-F1C080CC7A45}'
    Manufacturer='NKRO Switch contributors'; ARPNOMODIFY='1'
    ARPCOMMENTS='Unofficial Windows tray utility for compatible Wooting keyboards. Beta.'
    INSTALLLEVEL='1'; DISABLEADVTSHORTCUTS='1'
    DefaultUIFont='Normal'; SecureCustomProperties='OLDPRODUCTS;NEWERPRODUCTS'
}
foreach($p in $props.GetEnumerator()){Add-MsiRow Property @($p.Key,$p.Value)}
New-MsiTable Directory 'Directory CHAR(72) NOT NULL,Directory_Parent CHAR(72),DefaultDir CHAR(255) NOT NULL LOCALIZABLE' Directory
Add-MsiRow Directory @('TARGETDIR',$null,'SourceDir')
Add-MsiRow Directory @('LocalAppDataFolder','TARGETDIR','.')
Add-MsiRow Directory @('ProgramMenuFolder','TARGETDIR','.')
Add-MsiRow Directory @('AppDir','LocalAppDataFolder','NKRO')
New-MsiTable Feature 'Feature CHAR(38) NOT NULL,Feature_Parent CHAR(38),Title CHAR(64) LOCALIZABLE,Description CHAR(255) LOCALIZABLE,Display SHORT,Level SHORT NOT NULL,Directory_ CHAR(72),Attributes SHORT NOT NULL' Feature
Add-MsiRow Feature @('Main',$null,$title,'Tray utility',1,1,'AppDir',8)
New-MsiTable Component 'Component CHAR(72) NOT NULL,ComponentId CHAR(38),Directory_ CHAR(72) NOT NULL,Attributes SHORT NOT NULL,Condition CHAR(255),KeyPath CHAR(72)' Component
Add-MsiRow Component @('Application','{EB5D62F3-9A1D-4216-A398-22A5FD9865E9}','AppDir',260,$null,'InstalledVersion')
New-MsiTable FeatureComponents 'Feature_ CHAR(38) NOT NULL,Component_ CHAR(72) NOT NULL' 'Feature_,Component_'
Add-MsiRow FeatureComponents @('Main','Application')
New-MsiTable Registry 'Registry CHAR(72) NOT NULL,Root SHORT NOT NULL,Key CHAR(255) NOT NULL LOCALIZABLE,Name CHAR(255) LOCALIZABLE,Value CHAR(0) LOCALIZABLE,Component_ CHAR(72) NOT NULL' Registry
Add-MsiRow Registry @('InstalledVersion',1,'Software\Wooting-NKRO-Switch','InstalledVersion',$version,'Application')
New-MsiTable File 'File CHAR(72) NOT NULL,Component_ CHAR(72) NOT NULL,FileName CHAR(255) NOT NULL LOCALIZABLE,FileSize LONG NOT NULL,Version CHAR(72),Language CHAR(20),Attributes SHORT,Sequence SHORT NOT NULL' File
Add-MsiRow File @($exe,'Application',"NKRO.EXE|$exe",[int](Get-Item $source).Length,"$version.0",$null,512,1)
New-MsiTable Media 'DiskId SHORT NOT NULL,LastSequence SHORT NOT NULL,DiskPrompt CHAR(64) LOCALIZABLE,Cabinet CHAR(255),VolumeLabel CHAR(32),Source CHAR(72)' DiskId
Add-MsiRow Media @(1,1,$null,'#app.cab',$null,$null)
$stream=$engine.CreateRecord(2)
$stream.StringData(1)='app.cab'
$stream.SetStream(2,$cab)
$sv=$db.OpenView('INSERT INTO `_Streams` (`Name`,`Data`) VALUES (?,?)')
$sv.Execute($stream)
$sv.Close()
$null=[Runtime.InteropServices.Marshal]::FinalReleaseComObject($stream)
New-MsiTable Shortcut 'Shortcut CHAR(72) NOT NULL,Directory_ CHAR(72) NOT NULL,Name CHAR(128) NOT NULL LOCALIZABLE,Component_ CHAR(72) NOT NULL,Target CHAR(72) NOT NULL,Arguments CHAR(255),Description CHAR(255) LOCALIZABLE,Hotkey SHORT,Icon_ CHAR(72),IconIndex SHORT,ShowCmd SHORT,WkDir CHAR(72),DisplayResourceDLL CHAR(255),DisplayResourceId SHORT,DescriptionResourceDLL CHAR(255),DescriptionResourceId SHORT' Shortcut
Add-MsiRow Shortcut @('AppShortcut','ProgramMenuFolder',"NKRO|$title",'Application',"[#$exe]",$null,$title,$null,$null,$null,1,'AppDir',$null,$null,$null,$null)
New-MsiTable RemoveFile 'FileKey CHAR(72) NOT NULL,Component_ CHAR(72) NOT NULL,FileName CHAR(255) LOCALIZABLE,DirProperty CHAR(72) NOT NULL,InstallMode SHORT NOT NULL' FileKey
Add-MsiRow RemoveFile @('RemoveEmptyAppDir','Application',$null,'AppDir',2)
New-MsiTable Upgrade 'UpgradeCode CHAR(38) NOT NULL,VersionMin CHAR(20),VersionMax CHAR(20),Language CHAR(255),Attributes LONG NOT NULL,Remove CHAR(255),ActionProperty CHAR(72) NOT NULL' 'UpgradeCode,VersionMin,VersionMax,Language,Attributes'
Add-MsiRow Upgrade @($props.UpgradeCode,'0.0.0',$version,$null,256,$null,'OLDPRODUCTS')
Add-MsiRow Upgrade @($props.UpgradeCode,$version,$null,$null,258,$null,'NEWERPRODUCTS')
New-MsiTable LaunchCondition 'Condition CHAR(255) NOT NULL,Description CHAR(255) NOT NULL LOCALIZABLE' Condition
Add-MsiRow LaunchCondition @('Installed OR NOT NEWERPRODUCTS','This version or a later version is already installed.')
Add-MsiRow LaunchCondition @('Installed OR (VersionNT64 AND NOT ALLUSERS)','Install this x64 utility for the current Windows user only.')
New-MsiTable CustomAction 'Action CHAR(72) NOT NULL,Type SHORT NOT NULL,Source CHAR(72),Target CHAR(255)' Action
Add-MsiRow CustomAction @('SetLocation',51,'ARPINSTALLLOCATION','[AppDir]')
# The helper runs in the installing user's context at commit only, even
# when the application file is missing. It receives no registry contents.
New-MsiTable Binary 'Name CHAR(72) NOT NULL,Data OBJECT NOT NULL' Name
$bin=$engine.CreateRecord(2)
$bin.StringData(1)='StartupTool'
$bin.SetStream(2,$helper)
$bv=$db.OpenView($insert['Binary'])
$bv.Execute($bin)
$bv.Close()
$null=[Runtime.InteropServices.Marshal]::FinalReleaseComObject($bv)
$null=[Runtime.InteropServices.Marshal]::FinalReleaseComObject($bin)
# 1538 = embedded EXE (2) + in-script (1024) + commit (512).
Add-MsiRow CustomAction @('ReconcileStartup',1538,'StartupTool','install')
Add-MsiRow CustomAction @('RemoveStartup',1538,'StartupTool','remove')
New-MsiTable TextStyle 'TextStyle CHAR(72) NOT NULL,FaceName CHAR(32) NOT NULL,Size SHORT NOT NULL,Color LONG,StyleBits SHORT' TextStyle
Add-MsiRow TextStyle @('Normal','Segoe UI',9,$null,0)
Add-MsiRow TextStyle @('Heading','Segoe UI',13,3158064,1)
New-MsiTable Dialog 'Dialog CHAR(72) NOT NULL,HCentering SHORT NOT NULL,VCentering SHORT NOT NULL,Width SHORT NOT NULL,Height SHORT NOT NULL,Attributes LONG,Title CHAR(128) LOCALIZABLE,Control_First CHAR(50) NOT NULL,Control_Default CHAR(50),Control_Cancel CHAR(50)' Dialog
New-MsiTable Control 'Dialog_ CHAR(72) NOT NULL,Control CHAR(50) NOT NULL,Type CHAR(20) NOT NULL,X SHORT NOT NULL,Y SHORT NOT NULL,Width SHORT NOT NULL,Height SHORT NOT NULL,Attributes LONG,Property CHAR(50),Text CHAR(0) LOCALIZABLE,Control_Next CHAR(50),Help CHAR(50) LOCALIZABLE' 'Dialog_,Control'
New-MsiTable ControlEvent 'Dialog_ CHAR(72) NOT NULL,Control_ CHAR(50) NOT NULL,Event CHAR(50) NOT NULL,Argument CHAR(255) NOT NULL,Condition CHAR(255),Ordering SHORT' 'Dialog_,Control_,Event,Argument,Condition'
function New-SetupPage($id,$heading,$intro,$detail,$button,$event,$arg) {
    $next=if($id -eq 'Done'){'Go'}else{'Cancel'}
    Add-MsiRow Dialog @($id,50,50,358,176,3,'[ProductName] Setup','Go','Go',$next)
    Add-MsiRow Control @($id,'Title','Text',16,14,330,24,3,$null,('{&Heading}'+$heading),$null,$null)
    Add-MsiRow Control @($id,'Body','Text',16,48,326,45,3,$null,$intro,$null,$null)
    Add-MsiRow Control @($id,'Detail','Text',16,95,326,38,3,$null,$detail,$null,$null)
    Add-MsiRow Control @($id,'Line','Line',0,137,358,1,1,$null,$null,$null,$null)
    Add-MsiRow Control @($id,'Go','PushButton',182,146,76,20,3,$null,$button,$next,$null)
    Add-MsiRow ControlEvent @($id,'Go',$event,$arg,'1',1)
    if ($next -eq 'Cancel') {
        Add-MsiRow Control @($id,'Cancel','PushButton',264,146,76,20,3,$null,'Cancel','Go',$null)
        Add-MsiRow ControlEvent @($id,'Cancel','EndDialog','Exit','1',1)
    }
}
New-SetupPage 'Welcome' 'Wooting NKRO Switch' 'Install [ProductVersion] beta for this account. Exit the tray app first. Setup keeps your sign-in setting and cleans up broken or duplicate NKRO startup entries.' 'Install location: [AppDir]' 'Install' 'EndDialog' 'Return'
New-SetupPage 'Maintain' 'Remove Wooting NKRO Switch?' 'Exit the tray app first. Setup removes the app, Start menu shortcut and sign-in entries for this installation.' 'Your keyboard settings and saved calibration will be kept.' 'Remove' 'Remove' 'ALL'
Add-MsiRow ControlEvent @('Maintain','Go','EndDialog','Return','1',2)
New-SetupPage 'Done' 'Setup complete' 'Windows has finished updating Wooting NKRO Switch.' 'After installation, open Wooting NKRO Switch from Start. Select your keyboard and follow the calibration prompts.' 'Finish' 'EndDialog' 'Return'
foreach ($table in 'InstallExecuteSequence','InstallUISequence'){
    New-MsiTable $table 'Action CHAR(72) NOT NULL,Condition CHAR(255),Sequence SHORT' Action
    foreach ($step in @(@('FindRelatedProducts',$null,25),@('LaunchConditions',$null,100),@('CostInitialize',$null,800),@('FileCost',$null,900),@('CostFinalize',$null,1000))){
        Add-MsiRow $table $step
    }
}
foreach ($step in @(@('Welcome','NOT Installed AND UILevel = 5',1200),@('Maintain','Installed AND NOT REMOVE AND NOT REINSTALL AND UILevel = 5',1210),@('ExecuteAction',$null,1300),@('Done','UILevel = 5 AND NOT REMOVE',-1))){
    Add-MsiRow InstallUISequence $step
}
$steps = [ordered]@{
    SetLocation=1010; InstallValidate=1400; InstallInitialize=1500
    RemoveExistingProducts=1510; ProcessComponents=1600; UnpublishFeatures=1800
    RemoveRegistryValues=2600; RemoveShortcuts=3200; RemoveFiles=3500
    InstallFiles=4000; CreateShortcuts=4500; WriteRegistryValues=5000
    RegisterUser=6000; RegisterProduct=6100; PublishFeatures=6300; PublishProduct=6400; InstallFinalize=6600
}
foreach($entry in $steps.GetEnumerator()){ Add-MsiRow InstallExecuteSequence @($entry.Key,$null,$entry.Value) }
# During a major upgrade only the incoming product may touch sign-in.
Add-MsiRow InstallExecuteSequence @('ReconcileStartup','NOT UPGRADINGPRODUCTCODE AND NOT (REMOVE~="ALL") AND $Application=3',6500)
Add-MsiRow InstallExecuteSequence @('RemoveStartup','REMOVE~="ALL" AND NOT UPGRADINGPRODUCTCODE',6510)
$db.Commit()
$null=[Runtime.InteropServices.Marshal]::FinalReleaseComObject($sv)
$null=[Runtime.InteropServices.Marshal]::FinalReleaseComObject($db)
[GC]::Collect()
[GC]::WaitForPendingFinalizers()
$target=Join-Path $out $package
Copy-Item -LiteralPath $msi -Destination $target -Force
Remove-Item -LiteralPath $cab,$msi,$helper
Remove-Item -LiteralPath $work
$line=(Get-FileHash -LiteralPath $target).Hash.ToLowerInvariant()+'  '+$package
Set-Content -LiteralPath (Join-Path $out 'SHA256SUMS.txt') -Value $line -Encoding ASCII
Write-Output $line
