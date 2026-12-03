[CmdletBinding()]
param([string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$backend = Join-Path $projectRoot 'backend'
$approvedOutput = [IO.Path]::GetFullPath((Join-Path $projectRoot 'release'))
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) { $OutputDirectory = $approvedOutput }
$requestedOutput = [IO.Path]::GetFullPath($OutputDirectory)
if ($requestedOutput -ne $approvedOutput) { throw "Output directory must be $approvedOutput" }
$OutputDirectory = $requestedOutput
$javaFiles = @(Get-ChildItem (Join-Path $backend 'src\main\java') -Recurse -Filter *.java | ForEach-Object FullName)
$testJavaFiles = @(Get-ChildItem (Join-Path $backend 'src\test\java') -Recurse -Filter *.java -ErrorAction SilentlyContinue | ForEach-Object FullName)
if ($javaFiles.Count -eq 0) { throw 'No backend Java source files found.' }
$expected = Get-Content (Join-Path $backend 'dependencies.sha256')
foreach ($line in $expected) { if ($line -match '^([0-9A-F]{64})  lib/(.+)$') { $actual=(Get-FileHash (Join-Path $backend ('lib\'+$Matches[2])) -Algorithm SHA256).Hash; if ($actual -ne $Matches[1]) { throw "离线依赖校验和不匹配: $($Matches[2])" } } }
if (Test-Path -LiteralPath $OutputDirectory) { Remove-Item -LiteralPath $OutputDirectory -Recurse -Force }
$classes=Join-Path $OutputDirectory 'classes'; New-Item -ItemType Directory -Force $classes,(Join-Path $OutputDirectory 'lib'),(Join-Path $OutputDirectory 'frontend') | Out-Null
$classpath = ((Get-ChildItem (Join-Path $backend 'lib') -Filter *.jar | ForEach-Object FullName) -join ';')
& javac --release 11 -encoding UTF-8 -cp $classpath -d $classes $javaFiles
if ($LASTEXITCODE -ne 0) { throw 'Java compilation failed.' }
$migrationDir = Join-Path $classes 'db\migration'
New-Item -ItemType Directory -Force $migrationDir | Out-Null
Get-ChildItem (Join-Path $backend 'src\main\resources\db\migration') -Filter 'V???__*.sql' -File | Copy-Item -Destination $migrationDir
foreach ($line in $expected) {
  $relative = ($line -split '\s+', 2)[1]
  Copy-Item -LiteralPath (Join-Path $backend $relative) -Destination (Join-Path $OutputDirectory $relative)
}
foreach ($relative in Get-Content (Join-Path $PSScriptRoot 'release-files.txt')) {
  $destination = Join-Path $OutputDirectory $relative
  New-Item -ItemType Directory -Force (Split-Path $destination -Parent) | Out-Null
  Copy-Item -LiteralPath (Join-Path $projectRoot $relative) -Destination $destination
}
Copy-Item (Join-Path $backend 'dependencies.sha256') (Join-Path $OutputDirectory 'dependencies.sha256') -Force
$manifest = Join-Path $OutputDirectory 'MANIFEST.MF'
$dependencies = @($expected | ForEach-Object { ($_ -split '\s+', 2)[1] })
$classPathLine = 'Class-Path: ' + ($dependencies -join ' ')
$lines = @('Manifest-Version: 1.0', 'Main-Class: org.example.ipam.IpamApplication')
while ($classPathLine.Length -gt 70) {
  $lines += $classPathLine.Substring(0, 70)
  $classPathLine = ' ' + $classPathLine.Substring(70)
}
$lines += $classPathLine
[IO.File]::WriteAllText($manifest, ($lines -join "`r`n") + "`r`n`r`n", [Text.Encoding]::ASCII)
& jar cfm (Join-Path $OutputDirectory 'ipam-stage3.jar') $manifest -C $classes .
if ($LASTEXITCODE -ne 0) { throw 'JAR packaging failed.' }
if ($testJavaFiles.Count -gt 0) {
  & javac --release 11 -encoding UTF-8 -cp ($classpath + ';' + $classes) -d $classes $testJavaFiles
  if ($LASTEXITCODE -ne 0) { throw 'Java smoke-test compilation failed.' }
}
Remove-Item -LiteralPath $manifest -Force
Get-FileHash (Join-Path $OutputDirectory 'ipam-stage3.jar') -Algorithm SHA256 | Format-List
Write-Output "Release directory created: $OutputDirectory"
