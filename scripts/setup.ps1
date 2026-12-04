$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)
$dotnet = if (Test-Path '.tools/dotnet/dotnet.exe') { (Resolve-Path '.tools/dotnet/dotnet.exe').Path } else { 'dotnet' }
$env:DOTNET_CLI_HOME = Join-Path $PWD '.tools'
& $dotnet restore POS.sln
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& $dotnet build POS.sln -c Release --no-restore
if ($LASTEXITCODE) { exit $LASTEXITCODE }
foreach ($db in 'data/pos.db','data/pos_demo.db') {
    if (Test-Path -LiteralPath $db) { python -B scripts/database.py $db --verify }
    elseif ($db -eq 'data/pos_demo.db') { python -B scripts/database.py $db --seed }
    else { python -B scripts/database.py $db }
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
