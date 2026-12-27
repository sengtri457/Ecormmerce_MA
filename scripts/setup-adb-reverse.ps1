param(
    [string]$EnvFile = ".env",
    [string]$DeviceId = "",
    [int]$Port = 0
)

$ErrorActionPreference = "Continue"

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

try {
    if ($Port -le 0) {
        $repoRoot = Split-Path -Parent $PSScriptRoot
        if ([System.IO.Path]::IsPathRooted($EnvFile)) {
            $envPath = $EnvFile
        } else {
            $envPath = Join-Path $repoRoot $EnvFile
        }

        $effectiveUrl = "http://localhost:8080/api/v1"
        if (Test-Path -LiteralPath $envPath) {
            $envVars = Parse-DotEnvFile -Path $envPath
            if ($envVars.ContainsKey("API_BASE_URL") -and -not [string]::IsNullOrWhiteSpace($envVars["API_BASE_URL"])) {
                $effectiveUrl = $envVars["API_BASE_URL"].TrimEnd("/")
            }
        }

        [System.Uri]$parsedUri = $null
        if (-not [System.Uri]::TryCreate($effectiveUrl, [System.UriKind]::Absolute, [ref]$parsedUri)) {
            exit 0
        }

        $hostLower = $parsedUri.Host.ToLowerInvariant()
        if ($hostLower -notin @("localhost", "127.0.0.1", "::1", "[::1]")) {
            exit 0
        }

        $Port = if ($parsedUri.Port -gt 0) { $parsedUri.Port } else { 8080 }
    }

    $adbCmd = Get-Command adb -ErrorAction SilentlyContinue
    $adbCandidates = @()
    if ($adbCmd) { $adbCandidates += $adbCmd.Source }
    if ($env:LOCALAPPDATA) { $adbCandidates += Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe" }
    if ($env:ANDROID_HOME) { $adbCandidates += Join-Path $env:ANDROID_HOME "platform-tools\adb.exe" }
    if ($env:ANDROID_SDK_ROOT) { $adbCandidates += Join-Path $env:ANDROID_SDK_ROOT "platform-tools\adb.exe" }
    $adbPath = $adbCandidates | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1

    if (-not $adbPath) {
        exit 0
    }

    $deviceLines = & $adbPath devices
    $physicalSerials = @()
    foreach ($line in $deviceLines) {
        if ($line -match "^\s*(\S+)\s+device\b") {
            $serial = $Matches[1]
            if (-not $serial.StartsWith("emulator-")) {
                $physicalSerials += $serial
            }
        }
    }

    $targetSerials = if (-not [string]::IsNullOrWhiteSpace($DeviceId)) {
        if ($physicalSerials -contains $DeviceId) {
            @($DeviceId)
        } else {
            exit 0
        }
    } else {
        $physicalSerials
    }

    foreach ($serial in $targetSerials) {
        & $adbPath -s $serial reverse "tcp:$Port" "tcp:$Port" | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "  ADB_REVERSE  : tcp:$Port -> tcp:$Port on $serial (physical Android device)" -ForegroundColor Green
        } else {
            Write-Host "  ADB_REVERSE  : failed on $serial (exit code $LASTEXITCODE)" -ForegroundColor Yellow
        }
    }
} catch {
    Write-Host "  ADB_REVERSE  : warning - $($_.Exception.Message)" -ForegroundColor Yellow
}

exit 0
