param(
    [string]$EnvFile = ".env",
    [switch]$UseExactUrl,
    [switch]$SkipFlutterTest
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

function Invoke-BackendProbe {
    param(
        [string]$Label,
        [string]$Url,
        [hashtable]$Headers = @{},
        [scriptblock]$Summarize
    )
    try {
        $response = Invoke-RestMethod -Uri $Url -Method Get -Headers $Headers -TimeoutSec 8
        $detail = ""
        if ($Summarize) {
            $detail = & $Summarize $response
        }
        if ([string]::IsNullOrWhiteSpace($detail)) {
            Write-Host "[PASS] $Label -> $Url" -ForegroundColor Green
        } else {
            Write-Host "[PASS] $Label -> $detail" -ForegroundColor Green
        }
        return @{ Ok = $true; Response = $response }
    } catch {
        Write-Host "[FAIL] $Label -> $Url ($($_.Exception.Message))" -ForegroundColor Red
        return @{ Ok = $false; Response = $null }
    }
}

$envVars = Parse-DotEnvFile -Path $envPath
$configuredBaseUrl = "http://localhost:8080/api/v1"
if ($envVars.ContainsKey("API_BASE_URL") -and -not [string]::IsNullOrWhiteSpace($envVars["API_BASE_URL"])) {
    $configuredBaseUrl = $envVars["API_BASE_URL"].TrimEnd("/")
}

$probeBaseUrl = $configuredBaseUrl
if (($configuredBaseUrl -match "10\.0\.2\.2") -and (-not $UseExactUrl)) {
    $probeBaseUrl = $configuredBaseUrl -replace "10\.0\.2\.2", "localhost"
    Write-Host "NOTE: API_BASE_URL uses Android Emulator loopback alias '10.0.2.2'." -ForegroundColor Yellow
    Write-Host "      Probing '$probeBaseUrl' from Windows host instead (pass -UseExactUrl to disable)." -ForegroundColor Yellow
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

Write-Host ""
Write-Host "=== ClothesDev Backend Connectivity Check ===" -ForegroundColor Cyan
Write-Host "Env file       : $envPath"
Write-Host "Configured URL : $configuredBaseUrl"
Write-Host "Probing URL    : $probeBaseUrl"
Write-Host ""

$allPassed = $true

$settingsRes = Invoke-BackendProbe -Label "GET /storefront/settings" -Url "$probeBaseUrl/storefront/settings" -Summarize {
    param($res)
    $p = $res.payload
    if ($null -ne $p) {
        $name = if ($p.storeName) { $p.storeName } else { "(unnamed)" }
        $currency = if ($p.currency) { $p.currency } else { "(n/a)" }
        return "store='$name', currency='$currency'"
    }
    return "payload received"
}
if (-not $settingsRes.Ok) { $allPassed = $false }

$bannersRes = Invoke-BackendProbe -Label "GET /storefront/banners" -Url "$probeBaseUrl/storefront/banners" -Summarize {
    param($res)
    $count = @($res.payload).Count
    return "$count banner(s)"
}
if (-not $bannersRes.Ok) { $allPassed = $false }

$departmentsRes = Invoke-BackendProbe -Label "GET /catalog/departments" -Url "$probeBaseUrl/catalog/departments" -Summarize {
    param($res)
    $count = @($res.payload).Count
    return "$count department(s)"
}
if (-not $departmentsRes.Ok) { $allPassed = $false }

$productCount = -1
$productsRes = Invoke-BackendProbe -Label "GET /catalog/products?page=0&size=5" -Url "$probeBaseUrl/catalog/products?page=0&size=5" -Summarize {
    param($res)
    $items = @($res.payload)
    $total = $items.Count
    if ($null -ne $res.metadata -and $null -ne $res.metadata.totalElements) {
        $total = $res.metadata.totalElements
    } elseif ($null -ne $res.pagination -and $null -ne $res.pagination.totalElements) {
        $total = $res.pagination.totalElements
    }
    return "$($items.Count) returned (total=$total)"
}
if (-not $productsRes.Ok) {
    $allPassed = $false
} elseif ($null -ne $productsRes.Response) {
    $productCount = @($productsRes.Response.payload).Count
    if ($productCount -eq 0) {
        Write-Host "TIP: Catalog returned 0 products. Seed dev catalog in backend repo with:" -ForegroundColor Yellow
        Write-Host "     .\backend\scripts\seed-dev-catalog.ps1" -ForegroundColor Cyan
    }
}

Write-Host ""
$hasSupabase = (-not [string]::IsNullOrWhiteSpace($supabaseUrl)) -and `
               (-not [string]::IsNullOrWhiteSpace($supabaseKey)) -and `
               (-not (Test-IsPlaceholder $supabaseUrl)) -and `
               (-not (Test-IsPlaceholder $supabaseKey))

if ($hasSupabase) {
    $sbHeaders = @{ "apikey" = $supabaseKey }
    $sbRes = Invoke-BackendProbe -Label "Supabase Auth /auth/v1/health" -Url "$supabaseUrl/auth/v1/health" -Headers $sbHeaders -Summarize {
        param($res)
        if ($null -ne $res.version) {
            return "healthy (version=$($res.version))"
        }
        return "healthy"
    }
    if (-not $sbRes.Ok) { $allPassed = $false }
} else {
    Write-Host "[SKIP] Supabase Auth health check (SUPABASE_URL / SUPABASE_ANON_KEY not configured - guest mode)" -ForegroundColor Yellow
}

if ((-not $SkipFlutterTest) -and $allPassed) {
    Write-Host ""
    Write-Host "=== Running Live Flutter Repository Contract Test ===" -ForegroundColor Cyan
    Push-Location $repoRoot
    try {
        & flutter test test/live/backend_connection_test.dart `
            "--dart-define-from-file=$envPath" `
            "--dart-define=RUN_LIVE_BACKEND_TEST=true" `
            "--dart-define=API_BASE_URL=$probeBaseUrl"
        if ($LASTEXITCODE -ne 0) {
            $allPassed = $false
        }
    } finally {
        Pop-Location
    }
}

Write-Host ""
if ($allPassed) {
    Write-Host "RESULT: PASS - Backend connection verified." -ForegroundColor Green
    exit 0
} else {
    Write-Host "RESULT: FAIL - One or more checks failed." -ForegroundColor Red
    Write-Host "Hint: Start ecommerce-MA-backend with the supabase profile:" -ForegroundColor Yellow
    Write-Host '  .\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=supabase"' -ForegroundColor Cyan
    exit 1
}
