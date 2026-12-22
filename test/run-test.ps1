# TEST BUILDS ONLY. Starts one copy of the test build (asconfig.test.json), see TestDriver.as.
#
#   .\test\run-test.ps1 -Name a -User airtest1 -Protocol rtmpte -PassFile C:\somewhere\pass.txt
#   Add-Content bin\test\run\a\cmd.txt "say hello"
#
# Each name is a separate app to AIR, so several can run at once, each with its own saved settings.
param(
	[Parameter(Mandatory=$true)][string]$Name,
	[string]$User,
	[string]$Protocol = 'rtmpe',
	[string]$Room = 'lobby',
	[string]$Server = 'test',
	[string]$PassFile,
	[string]$Adl = 'C:\share\dev\AIR\AIRSDK\AIRSDK_51.5.1\bin\adl64.exe'
)

$bin = (Resolve-Path "$PSScriptRoot\..\bin\test").Path
$run = "$bin\run\$Name"
New-Item -ItemType Directory -Force $run | Out-Null
Remove-Item "$run\cmd.txt", "$run\log.txt", "$run\trace.txt" -ErrorAction SilentlyContinue

$xml = [IO.File]::ReadAllText("$bin\HotTub_beta_AIR-app.xml")
$xml = $xml.Replace('<id>me.whohacked.HotTub</id>', "<id>me.whohacked.HotTub.test.$Name</id>")
[IO.File]::WriteAllText("$run\app.xml", $xml)

# the ObsCameraFix extension, unpacked by the build
$extDir = "$bin\.as3mxml-unpackaged-anes"

$appArgs = @("server=$Server", "protocol=$Protocol", "room=$Room", "cmdfile=$run\cmd.txt", "logfile=$run\log.txt")
if ($User) { $appArgs += "user=$User" }
if ($PassFile) { $appArgs += "passfile=$PassFile" }

$quoted = (@('-extdir', $extDir, "$run\app.xml", $bin, '--') + $appArgs | ForEach-Object { '"' + $_ + '"' }) -join ' '
$p = Start-Process $Adl -ArgumentList $quoted -RedirectStandardError "$run\trace.txt" -RedirectStandardOutput "$run\stdout.txt" -PassThru
Set-Content "$run\pid.txt" $p.Id
"started $Name, process $($p.Id), output in $run"
