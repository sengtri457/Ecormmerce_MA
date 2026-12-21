param(
    [string]$EnvFile = ".env",
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$FlutterArgs
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
if ([System.IO.Path]::IsPathRooted($EnvFile)) {
    $envPath = $EnvFile
} else {
    $envPath = Join-Path $repoRoot $EnvFile
}

if (-not (Test-Path -LiteralPath $envPath)) {
    Write-Host "Environment file not found: $envPath" -ForegroundColor Red
    Write-Host "Create it first:" -ForegroundColor Yellow
    Write-Host "  Copy-Item .env.example .env" -ForegroundColor Cyan
    exit 1
}

function Parse-DotEnvFile {
    param([string]$Path)
    $map = @{}
    foreach ($rawLine in Get-Content -LiteralPath $Path) {
        $line = $rawLine.Trim()
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("#")) {
            continue
        }
        if ($line.StartsWith("export ")) {
            $line = $line.Substring(7).Trim()
        }
        $idx = $line.IndexOf("=")
        if ($idx -le 0) {
            continue
        }
        $key = $line.Substring(0, $idx).Trim()
        $val = $line.Substring($idx + 1).Trim()
        if ($val.Length -ge 2) {
            $first = $val[0]
            $last = $val[$val.Length - 1]
            if (($first -eq '"' -and $last -eq '"') -or ($first -eq "'" -and $last -eq "'")) {
                $val = $val.Substring(1, $val.Length - 2).Trim()
            }
        }
        if (-not [string]::IsNullOrWhiteSpace($key)) {
            $map[$key] = $val
        }
    }
    return $map
}

function Test-IsPlaceholder {
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $false }
    return ($Value.Contains("<") -and $Value.Contains(">"))
}

$envVars = Parse-DotEnvFile -Path $envPath
$apiBaseUrl = ""
if ($envVars.ContainsKey("API_BASE_URL")) {
    $apiBaseUrl = $envVars["API_BASE_URL"].TrimEnd("/")
}
$supabaseUrl = ""
if ($envVars.ContainsKey("SUPABASE_URL")) {
    $supabaseUrl = $envVars["SUPABASE_URL"].TrimEnd("/")
}
$supabaseKey = ""
if ($envVars.ContainsKey("SUPABASE_ANON_KEY") -and -not [string]::IsNullOrWhiteSpace($envVars["SUPABASE_ANON_KEY"])) {
    $supabaseKey = $envVars["SUPABASE_ANON_KEY"]
} elseif ($envVars.ContainsKey("SUPABASE_PUBLISHABLE_KEY")) {
    $supabaseKey = $envVars["SUPABASE_PUBLISHABLE_KEY"]
}

$hasSupabase = (-not [string]::IsNullOrWhiteSpace($supabaseUrl)) -and `
               (-not [string]::IsNullOrWhiteSpace($supabaseKey)) -and `
               (-not (Test-IsPlaceholder $supabaseUrl)) -and `
               (-not (Test-IsPlaceholder $supabaseKey))

Write-Host "Launching MA Studio Flutter App with env: $envPath" -ForegroundColor Cyan
if ([string]::IsNullOrWhiteSpace($apiBaseUrl)) {
    Write-Host "  API_BASE_URL : (platform default: 10.0.2.2 on Android, localhost elsewhere)"
} else {
    Write-Host "  API_BASE_URL : $apiBaseUrl"
}
if ($hasSupabase) {
    Write-Host "  SUPABASE     : $supabaseUrl (configured, key hidden)"
} else {
    Write-Host "  SUPABASE     : not configured (guest storefront/catalog mode)" -ForegroundColor Yellow
}

$runArgs = @("run", "--dart-define-from-file=$envPath")
if ($FlutterArgs -and $FlutterArgs.Count -gt 0) {
    $runArgs += $FlutterArgs
}

Push-Location $repoRoot
try {
    & flutter @runArgs
    $exitCode = $LASTEXITCODE
} finally {
    Pop-Location
}

exit $exitCode
