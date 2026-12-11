$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'sql-test-runtime.ps1')
$before=Get-SqlTestThreadPowerState
$lease=Start-SqlTestRuntime
try {
    if(((Get-SqlTestThreadPowerState) -band 1) -ne 1){throw 'System-required request not active'}
    $nested=Start-SqlTestRuntime
    Stop-SqlTestRuntime $nested
    if(((Get-SqlTestThreadPowerState) -band 1) -ne 1){throw 'Nested cleanup released parent request'}
} finally { Stop-SqlTestRuntime $lease }
if((Get-SqlTestThreadPowerState) -ne $before){throw 'Normal cleanup did not restore original state'}
try {
    $failedLease=Start-SqlTestRuntime
    try { throw 'Simulated test failure' }
    finally { Stop-SqlTestRuntime $failedLease }
} catch {
    if($_.Exception.Message -ne 'Simulated test failure'){throw}
}
if((Get-SqlTestThreadPowerState) -ne $before){throw 'Failure cleanup did not restore original state'}
Stop-SqlTestRuntime $lease # cleanup lặp lại không được tạo yêu cầu mới
Write-Host 'PASS runtime power request: active, nested, success cleanup, failure cleanup and idempotent release'
