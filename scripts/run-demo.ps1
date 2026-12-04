param([int]$Port = 5186)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)
$dotnet = if (Test-Path '.tools/dotnet/dotnet.exe') { (Resolve-Path '.tools/dotnet/dotnet.exe').Path } else { 'dotnet' }
$dll = 'src/Pos/bin/Release/net8.0/Pos.dll'
if (!(Test-Path $dll)) { & $dotnet build POS.sln -c Release; if ($LASTEXITCODE) { exit $LASTEXITCODE } }
$env:POS_DB = Join-Path ([IO.Path]::GetTempPath()) ("pos05-demo-" + [guid]::NewGuid() + ".db")
python -B scripts/database.py $env:POS_DB --seed
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$env:ASPNETCORE_URLS = "http://127.0.0.1:$Port"
Write-Host "Demo DB: $env:POS_DB"
Write-Host "URL: $env:ASPNETCORE_URLS"
Set-Location 'src/Pos'
& $dotnet 'bin/Release/net8.0/Pos.dll'
exit $LASTEXITCODE
