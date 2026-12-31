[CmdletBinding(PositionalBinding = $false)]
param(
    [string]$EnvFile = ".env",
    # Declared explicitly, or PowerShell reads -d as its built-in -Debug switch.
    [Alias("d")]
    [string]$DeviceId = "",
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$FlutterArgs
)

if ($DeviceId) { $FlutterArgs += "-d", $DeviceId }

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

Write-Host "Launching ClothesDev app with env: $envPath" -ForegroundColor Cyan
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

$isWebTarget = $false
$hasWebPort = $false
$targetDeviceId = ""
if ($FlutterArgs) {
    for ($i = 0; $i -lt $FlutterArgs.Count; $i++) {
        $arg = $FlutterArgs[$i]
        if ($arg -match "^--web-port(=|$)") {
            $hasWebPort = $true
        }
        if ($arg -match "^--device-id=(.+)$") {
            $targetDeviceId = $Matches[1].Trim()
            $lowerDevice = $targetDeviceId.ToLowerInvariant()
            if ($lowerDevice -eq "chrome" -or $lowerDevice -eq "edge" -or $lowerDevice -eq "web-server") {
                $isWebTarget = $true
            }
        } elseif (($arg -eq "-d" -or $arg -eq "--device-id") -and ($i + 1 -lt $FlutterArgs.Count)) {
            $targetDeviceId = $FlutterArgs[$i + 1].Trim()
            $deviceVal = $targetDeviceId.ToLowerInvariant()
            if ($deviceVal -eq "chrome" -or $deviceVal -eq "edge" -or $deviceVal -eq "web-server") {
                $isWebTarget = $true
            }
        }
    }
}

if ($isWebTarget -and (-not $hasWebPort)) {
    $runArgs += "--web-port=3000"
    Write-Host "  WEB_PORT     : 3000 (auto-set to match backend CORS whitelist http://localhost:3000)" -ForegroundColor Yellow
}

if (-not $isWebTarget) {
    $adbReverseScript = Join-Path $PSScriptRoot "setup-adb-reverse.ps1"
    if (Test-Path -LiteralPath $adbReverseScript) {
        $adbArgs = @{ EnvFile = $envPath }
        if (-not [string]::IsNullOrWhiteSpace($targetDeviceId)) {
            $adbArgs["DeviceId"] = $targetDeviceId
        }
        & $adbReverseScript @adbArgs
    }
}

Push-Location $repoRoot
try {
    & flutter @runArgs
    $exitCode = $LASTEXITCODE
} finally {
    Pop-Location
}

exit $exitCode
