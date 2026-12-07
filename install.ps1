$ErrorActionPreference = 'Stop'

$TaskName = 'DailyBread - User Monitor'
$InstallDir = Join-Path $env:ProgramFiles 'DailyBread'
$AppPath = Join-Path $InstallDir 'DailyBread.ps1'
$DbUrl = 'https://raw.githubusercontent.com/UHD2026/dailybread/refs/heads/main/DB'
$TempFile = Join-Path $env:TEMP ("DB-{0}.tmp" -f [guid]::NewGuid())

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    New-Item -Path $InstallDir -ItemType Directory -Force | Out-Null

    Invoke-WebRequest -Uri $DbUrl -OutFile $TempFile -UseBasicParsing -TimeoutSec 30

    $Content = Get-Content -Path $TempFile -Raw

    if ([string]::IsNullOrWhiteSpace($Content) -or $Content.Trim() -in @('main','pending')) {
        throw 'Invalid or empty DB application.'
    }

    $Tokens = $null
    $ParseErrors = $null

    [System.Management.Automation.Language.Parser]::ParseFile(
        $TempFile, [ref]$Tokens, [ref]$ParseErrors
    ) | Out-Null

    if ($ParseErrors.Count -gt 0) {
        throw "Syntax error: $($ParseErrors[0].Message)"
    }

    Move-Item -Path $TempFile -Destination $AppPath -Force

    $PowerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

    $Action = New-ScheduledTaskAction `
        -Execute $PowerShellExe `
        -Argument "-NoProfile -WindowStyle Hidden -File `"$AppPath`""

    $Trigger = New-ScheduledTaskTrigger -AtLogOn

    $TaskPrincipal = New-ScheduledTaskPrincipal `
        -GroupId 'BUILTIN\Users' `
        -LogonType Group `
        -RunLevel Limited

    $Settings = New-ScheduledTaskSettingsSet `
        -MultipleInstances Parallel `
        -StartWhenAvailable `
        -ExecutionTimeLimit ([TimeSpan]::Zero)

    Register-ScheduledTask `
        -TaskName $TaskName `
        -Action $Action `
        -Trigger $Trigger `
        -Principal $TaskPrincipal `
        -Settings $Settings `
        -Description 'DailyBread user-session monitor.' `
        -Force | Out-Null

    if (-not (Test-Path $AppPath)) {
        throw 'Application installation verification failed.'
    }

    if (-not (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue)) {
        throw 'Scheduled task registration failed.'
    }

    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
finally {
    if (Test-Path $TempFile) {
        Remove-Item $TempFile -Force -ErrorAction SilentlyContinue
    }
}
