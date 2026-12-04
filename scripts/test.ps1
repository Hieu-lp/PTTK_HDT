param([switch]$Browser)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)
$dotnet = if (Test-Path '.tools/dotnet/dotnet.exe') { (Resolve-Path '.tools/dotnet/dotnet.exe').Path } else { 'dotnet' }
$env:DOTNET_CLI_HOME = Join-Path $PWD '.tools'
$env:PYTHONUTF8 = '1'
& $dotnet build POS.sln -c Release
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& $dotnet test POS.sln -c Release --no-build --no-restore
if ($LASTEXITCODE) { exit $LASTEXITCODE }
python -B scripts/test_database_windows.py
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$env:POS_TEST_DLL = (Resolve-Path 'src/Pos/bin/Release/net8.0/Pos.dll').Path
python -B tests/test_http.py
if ($LASTEXITCODE) { exit $LASTEXITCODE }
if ($Browser) {
    $env:PYTHONPATH = (Join-Path $PWD '.tools/browser-python') + ';' + $env:PYTHONPATH
    python -B tests/test_browser.py
    exit $LASTEXITCODE
}
