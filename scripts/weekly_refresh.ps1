# weekly_refresh.ps1 : called by the Power Automate Desktop flow "Weekly KPI refresh".
# Creates reports\YYYY-MM-DD\, exports the weekly KPI pack from PostgreSQL, logs the run.
# Password: read from %APPDATA%\postgresql\pgpass.conf (created by Gokul), never stored here.
$ErrorActionPreference = "Stop"
$root   = Split-Path -Parent $PSScriptRoot
$psql   = "C:\Program Files\PostgreSQL\18\bin\psql.exe"
$stamp  = Get-Date -Format "yyyy-MM-dd"
$outDir = Join-Path $root "reports\$stamp"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

Push-Location $outDir
try {
    & $psql -U postgres -h localhost -d olist_perf -w -f (Join-Path $root "sql\13_weekly_snapshot.sql")
    if ($LASTEXITCODE -ne 0) { throw "psql failed with exit code $LASTEXITCODE" }
} finally { Pop-Location }

$files = (Get-ChildItem $outDir -Filter *.csv).Count
"$((Get-Date).ToString('s')),$stamp,$files files,OK" | Add-Content (Join-Path $root "reports\run_log.csv")
Write-Output "Weekly report ready: $outDir ($files files)"
