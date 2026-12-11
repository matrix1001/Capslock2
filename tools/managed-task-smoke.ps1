# Managed scheduled-task smoke test. Run from a normal (non-sandboxed) terminal.
# This validates the OS side (create/run/query/end/delete). To test the app path,
# add a [Managed.Probe] entry with Kind=task, Task=<TaskName>, then use the panel.
param(
    [string]$TaskName = 'Capslock2Probe',
    [switch]$Keep
)

$ErrorActionPreference = 'Continue'

function Invoke-Schtasks([string[]]$Arguments) {
    $output = & schtasks.exe @Arguments 2>&1 | Out-String
    $code = $LASTEXITCODE
    [pscustomobject]@{ Code = $code; Output = $output.Trim() }
}

$action = 'cmd.exe /c timeout /t 30'
$created = $false
try {
    Write-Host "Creating scheduled task: $TaskName"
    $result = Invoke-Schtasks @('/create', '/tn', $TaskName, '/tr', $action, '/sc', 'once', '/st', '23:59', '/f')
    if ($result.Code -ne 0) {
        Write-Host $result.Output -ForegroundColor Red
        throw 'schtasks /create failed. Run this script in a normal terminal with Task Scheduler available.'
    }
    $created = $true

    Write-Host 'Running task...'
    $result = Invoke-Schtasks @('/run', '/tn', $TaskName)
    if ($result.Code -ne 0) { Write-Host $result.Output -ForegroundColor Red }
    Start-Sleep -Seconds 2

    Write-Host 'Querying task (verbose)...'
    $result = Invoke-Schtasks @('/query', '/tn', $TaskName, '/fo', 'LIST', '/v')
    Write-Host $result.Output

    Write-Host 'Ending task...'
    $result = Invoke-Schtasks @('/end', '/tn', $TaskName)
    Write-Host $result.Output
    Start-Sleep -Seconds 1

    Write-Host 'Task lifecycle completed.' -ForegroundColor Green
}
finally {
    if ($created -and -not $Keep) {
        Write-Host "Deleting scheduled task: $TaskName"
        $result = Invoke-Schtasks @('/delete', '/tn', $TaskName, '/f')
        Write-Host $result.Output
    } elseif ($Keep) {
        Write-Host "Task kept for manual inspection: $TaskName"
    }
}
