# Ca âm chẩn đoán: cố ý timeout SAU COMMIT, không coi thao tác lỗi là thành công.
$client=$null;$observer=$null
$probeAttempted=$false
$snapshots=[System.Collections.Generic.List[object]]::new()
$diagnosticFile=".local/timeout-after-commit-$databaseName.json"
$probeError=$null
$probe=[ordered]@{Database=$databaseName;Status='Running';CommandTimeoutSeconds=1;Purpose='Intentional diagnostic failure after COMMIT, not a successful application operation'}
try {
    $client=Open-Sql $databaseName
    $observer=Open-Sql $databaseName
    $command=$client.CreateCommand();$command.CommandTimeout=1
    $command.CommandText=ConvertTo-TestClock @'
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES('D_COMMIT_TIMEOUT',DATEADD(DAY,85,SYSUTCDATETIME()),'ND005');
COMMIT;
WAITFOR DELAY '00:00:03';
'@
    $sidCommand=$client.CreateCommand();$sidCommand.CommandText='SELECT @@SPID'
    $sid=[int]$sidCommand.ExecuteScalar()
    $probeAttempted=$true
    $task=$command.ExecuteNonQueryAsync()
    Start-Sleep -Milliseconds 100
    $snapshots.Add((Get-SqlTestConcurrencySnapshot $observer $sid 0 $task $null 'Before-client-timeout'))
    while(-not $task.IsCompleted){Start-Sleep -Milliseconds 20}
    try {[void]$task.GetAwaiter().GetResult()}
    catch {$probeError=Get-SqlTestError $_.Exception}
    $snapshots.Add((Get-SqlTestConcurrencySnapshot $observer $sid 0 $task $null 'After-client-timeout-before-dispose'))
    if($null -eq $probeError -or $probeError.Number -ne -2){throw 'Controlled timeout probe did not return SQL client -2'}
    $committed=Invoke-Sql "SELECT COUNT(*) FROM dbo.KHUNG_GIO_RANH WHERE MaKhungGio='D_COMMIT_TIMEOUT'" -Scalar
    if($committed -ne 1){throw 'Expected COMMIT before timeout was not observed; do not infer rollback or success from -2 alone'}
    $probe.Status='Passed';$probe.CommittedRows=$committed
    $script:results.Add([pscustomobject]@{Name='D01 client timeout sau COMMIT không đồng nghĩa rollback';Passed=$true;ExpectedError=-2;ActualError=-2;Scope='Diagnostic negative test';DiagnosticsFile=$diagnosticFile})
    Write-Host 'PASS D01 diagnostic negative test: deliberate client -2 after COMMIT, row persisted; operation itself is not PASS'
} catch {$probe.Status='Failed';$probe.Failure=$_.Exception.ToString();throw}
finally {
    $probe.Error=$probeError;$probe.Snapshots=@($snapshots.ToArray())
    try {$probe|ConvertTo-Json -Depth 10|Set-Content -LiteralPath (Join-Path $repoRoot $diagnosticFile) -Encoding UTF8}
    finally {
        if($null -ne $observer){$observer.Dispose()}
        if($null -ne $client){$client.Dispose()}
        if($probeAttempted){Invoke-Sql "DELETE dbo.KHUNG_GIO_RANH WHERE MaKhungGio='D_COMMIT_TIMEOUT';"}
    }
}

$concurrent=@($script:results | Where-Object {$_.PSObject.Properties.Name -contains 'Outcomes'})
if($concurrent.Count -ne 5){throw 'Expected five genuine two-session cases'}
foreach($case in $concurrent) {
    $trace=Get-Content -LiteralPath (Join-Path $repoRoot $case.DiagnosticsFile) -Raw|ConvertFrom-Json
    if($trace.Status -ne 'Passed' -or $trace.CommandTimeoutSeconds -ne 30 -or $trace.SessionA -eq $trace.SessionB -or
      @($trace.Snapshots | Where-Object Stage -eq 'Before-Dispose').Count -ne 1 -or
      @($trace.Snapshots | Where-Object Stage -eq 'A-at-WAITFOR').Count -ne 1){throw "Missing concurrency evidence: $($case.Name)"}
}
$script:results.Add([pscustomobject]@{Name='D02 lưu đủ SPID, task, chờ SQL và lỗi trước Dispose ở năm ca hai kết nối';Passed=$true;Scope='Test harness verification'})
Write-Host 'PASS D02 snapshots and complete errors saved before Dispose for all five two-session cases'
