# Hai kết nối thật, giao dịch thứ nhất giữ mở để giao dịch thứ hai tranh khóa.
. (Join-Path $PSScriptRoot 'sql-concurrency-observation.ps1')
function Test-Concurrent([string]$Name, [string]$First, [string]$Second, [string]$Verify,
    [int]$ExpectedCommits = 1, [int]$ExpectedError = 51002) {
    $a=$null;$b=$null;$observer=$null
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $snapshots=[System.Collections.Generic.List[object]]::new()
    $errors=[System.Collections.Generic.List[object]]::new()
    $script:concurrencyTraceNumber = 1 + [int]$script:concurrencyTraceNumber
    $traceFile = '.local/concurrency-{0}-{1:00}.json' -f $databaseName, $script:concurrencyTraceNumber
    $trace=[ordered]@{Name=$Name;Database=$databaseName;Status='Running';StartedUtc=[DateTime]::UtcNow.ToString('o');CommandTimeoutSeconds=30}
    $ta=$null;$tb=$null;$sidA=0;$sid=0;$outcomes=@()
    try {
        $a=Open-Sql $databaseName
        $b=Open-Sql $databaseName
        $observer=Open-Sql $databaseName
        $idA=$a.CreateCommand(); $idA.CommandText='SELECT @@SPID'; $sidA=[int]$idA.ExecuteScalar()
        $id=$b.CreateCommand(); $id.CommandText='SELECT @@SPID'; $sid=[int]$id.ExecuteScalar()
        $trace.SessionA=$sidA;$trace.SessionB=$sid
        $trace.ClientConnectionA=$a.ClientConnectionId.ToString();$trace.ClientConnectionB=$b.ClientConnectionId.ToString()
        $ca=$a.CreateCommand(); $ca.CommandTimeout=30
        $ca.CommandText="SET XACT_ABORT ON; BEGIN TRAN; $First WAITFOR DELAY '00:00:02'; COMMIT;"
        $cb=$b.CreateCommand(); $cb.CommandTimeout=30
        $cb.CommandText="SET XACT_ABORT ON; BEGIN TRAN; $Second COMMIT;"
        $ta=$ca.ExecuteNonQueryAsync()
        # Chờ A thực sự ghi xong và đang giữ transaction tại WAITFOR.
        # Không đoán tốc độ compile/ghi bằng một sleep 100 ms cố định.
        $firstReady=$false
        for($poll=0;$poll -lt 100;$poll++) {
            if((Invoke-Sql "SELECT COUNT(*) FROM sys.dm_exec_requests WHERE session_id=$sidA AND wait_type='WAITFOR'" -Scalar) -gt 0) { $firstReady=$true; break }
            if($ta.IsCompleted){break}
            Start-Sleep -Milliseconds 20
        }
        if(-not $firstReady){throw "$Name không quan sát được A ghi xong và giữ giao dịch, không tính PASS"}
        $snapshots.Add((Get-SqlTestConcurrencySnapshot $observer $sidA $sid $ta $tb 'A-at-WAITFOR'))
        $tb=$cb.ExecuteNonQueryAsync()
        $blocked=$false
        for($poll=0;$poll -lt 20;$poll++) {
            if((Invoke-Sql "SELECT COUNT(*) FROM sys.dm_exec_requests WHERE session_id=$sid AND blocking_session_id<>0" -Scalar) -gt 0) { $blocked=$true; break }
            if($tb.IsCompleted){break}
            Start-Sleep -Milliseconds 50
        }
        $snapshots.Add((Get-SqlTestConcurrencySnapshot $observer $sidA $sid $ta $tb 'B-submitted'))
        # Chờ completion có quan sát. Không đổi timeout của lệnh SQL hoặc retry.
        $nextSnapshot=3
        while(-not ($ta.IsCompleted -and $tb.IsCompleted)){
            if($watch.Elapsed.TotalSeconds -ge $nextSnapshot){
                $snapshots.Add((Get-SqlTestConcurrencySnapshot $observer $sidA $sid $ta $tb "Pending-$nextSnapshot-seconds"))
                $nextSnapshot+=5
            }
            if($watch.Elapsed.TotalSeconds -gt 40){
                $ca.Cancel();$cb.Cancel()
                throw "$Name vượt giới hạn quan sát; không coi giao dịch là đã thất bại hay thành công chỉ từ dữ liệu sau đó."
            }
            Start-Sleep -Milliseconds 25
        }
        foreach($task in @($ta,$tb)) {
            try { [void]$task.GetAwaiter().GetResult(); $outcomes+=0 }
            catch {
                $details=Get-SqlTestError $_.Exception
                $errors.Add($details)
                $outcomes+=$details.Number
            }
        }
        if(-not $blocked){throw "$Name không quan sát được hai giao dịch tranh khóa"}
        if(@($outcomes | Where-Object {$_ -eq 0}).Count -ne $ExpectedCommits){throw "$Name phải có $ExpectedCommits commit: $outcomes"}
        # 1205 không chứng minh được ràng buộc nào đúng. Lỗi sai nguyên nhân
        # phải làm ca kiểm thất bại, không gom mọi lỗi đồng thời thành PASS.
        if(@($outcomes | Where-Object {$_ -notin @(0,$ExpectedError)}).Count){throw "$Name phải bị từ chối bởi SQL $ExpectedError, kết quả: $outcomes"}
        Invoke-Sql $Verify
        $trace.Status='Passed'
        $script:results.Add([pscustomobject]@{Name=$Name;Passed=$true;Outcomes=$outcomes;ExpectedCommits=$ExpectedCommits;ExpectedError=$ExpectedError;BlockingObserved=$blocked;DiagnosticsFile=$traceFile})
        Write-Host "PASS $Name (2 sessions, observed blocking, SQL $outcomes)"
    } catch {
        $trace.Status='Failed';$trace.Failure=$_.Exception.ToString()
        throw
    } finally {
        # Lưu request/transaction trước Dispose để không mất bằng chứng chờ khóa.
        $trace.Tasks=@(foreach($task in @($ta,$tb)){
            if($null -eq $task){[pscustomobject]@{Status='NotStarted';Exception=$null}}
            else {
                [pscustomobject]@{
                    Status=$task.Status.ToString();IsCompleted=$task.IsCompleted;IsFaulted=$task.IsFaulted
                    Exception=$(if($task.IsFaulted){$task.Exception.ToString()}else{$null})
                }
            }
        })
        try {if($null -ne $observer){$snapshots.Add((Get-SqlTestConcurrencySnapshot $observer $sidA $sid $ta $tb 'Before-Dispose'))}}
        catch {$trace.ObserverFailure=$_.Exception.Message}
        $trace.EndedUtc=[DateTime]::UtcNow.ToString('o');$trace.ElapsedMilliseconds=$watch.ElapsedMilliseconds
        $trace.Outcomes=$outcomes;$trace.Errors=@($errors.ToArray());$trace.Snapshots=@($snapshots.ToArray())
        try {$trace | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $repoRoot $traceFile) -Encoding UTF8}
        finally {foreach($connection in @($observer,$a,$b)){if($null -ne $connection){$connection.Dispose()}}}
    }
}
