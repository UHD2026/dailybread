$ErrorActionPreference = 'Stop'

$InstallerUrl = 'https://raw.githubusercontent.com/UHD2026/dailybread/refs/heads/main/install.ps1'

$TempDir = Join-Path $env:TEMP 'DailyBreadDeploy'
$InstallerPath = Join-Path $TempDir 'install.ps1'

Write-Output 'Starting DailyBread deployment...'

try {

    # Confirm SYSTEM execution
    $Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $Username = $Identity.Name

    Write-Output "Execution identity: $Username"

    if ($Username -ne 'NT AUTHORITY\SYSTEM') {
        throw 'Deployment must run as NT AUTHORITY\SYSTEM.'
    }

    # Prepare temporary directory
    New-Item -Path $TempDir -ItemType Directory -Force |
        Out-Null

    # Enable TLS 1.2 for Windows PowerShell 5.1
    [Net.ServicePointManager]::SecurityProtocol = `
        [Net.SecurityProtocolType]::Tls12

    # Download installer
    Write-Output 'Downloading DailyBread installer...'

    Invoke-WebRequest `
        -Uri $InstallerUrl `
        -OutFile $InstallerPath `
        -UseBasicParsing `
        -TimeoutSec 30

    # Validate downloaded content
    $Content = Get-Content -Path $InstallerPath -Raw

    if ([string]::IsNullOrWhiteSpace($Content)) {
        throw 'Downloaded installer is empty.'
    }

    if ($Content.Trim() -eq 'pending') {
        throw 'GitHub installer is still a placeholder. Deployment aborted.'
    }

    if ($Content -notmatch 'Register-ScheduledTask') {
        throw 'Installer validation failed: expected installer content was not found.'
    }

    Write-Output 'Installer downloaded and basic validation passed.'

    # Execute installer
    Write-Output 'Executing DailyBread installer...'

    & $InstallerPath

    if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
        throw "Installer returned exit code $LASTEXITCODE."
    }

    Write-Output 'DailyBread deployment completed.'

    exit 0

}
catch {

    Write-Output "DAILYBREAD DEPLOYMENT FAILED: $($_.Exception.Message)"

    exit 1

}
finally {

    # Clean up downloaded installer
    if (Test-Path $TempDir) {
        Remove-Item $TempDir -Recurse -Force -ErrorAction SilentlyContinue
    }

}
