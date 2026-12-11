# Chẩn đoán test hai kết nối, không phải SQL nghiệp vụ hoặc công thức trong slide.
function Get-SqlTestConcurrencySnapshot($Connection,[int]$SessionA,[int]$SessionB,$TaskA,$TaskB,[string]$Stage) {
    $command=$Connection.CreateCommand()
    $command.CommandTimeout=5
    $command.CommandText=@"
SELECT s.session_id,s.status AS session_status,r.status AS request_status,
 r.command,r.wait_type,r.blocking_session_id,r.wait_resource,
 r.statement_start_offset,r.statement_end_offset,s.open_transaction_count,
 t.transaction_id,a.transaction_state,SYSUTCDATETIME() AS observed_utc
FROM sys.dm_exec_sessions s
LEFT JOIN sys.dm_exec_requests r ON r.session_id=s.session_id
LEFT JOIN sys.dm_tran_session_transactions t ON t.session_id=s.session_id
LEFT JOIN sys.dm_tran_active_transactions a ON a.transaction_id=t.transaction_id
WHERE s.session_id IN ($SessionA,$SessionB);
"@
    $reader=$command.ExecuteReader()
    $rows=[System.Collections.Generic.List[object]]::new()
    try {
        while($reader.Read()){
            $row=[ordered]@{}
            for($column=0;$column -lt $reader.FieldCount;$column++){
                $row[$reader.GetName($column)]=if($reader.IsDBNull($column)){$null}else{$reader.GetValue($column)}
            }
            $rows.Add($row)
        }
    } finally { $reader.Dispose();$command.Dispose() }
    return [pscustomobject]@{
        Stage=$Stage;ClientUtc=[DateTime]::UtcNow.ToString('o')
        TaskA=$(if($TaskA){$TaskA.Status.ToString()}else{'NotStarted'})
        TaskB=$(if($TaskB){$TaskB.Status.ToString()}else{'NotStarted'})
        Sessions=@($rows.ToArray())
    }
}
function Get-SqlTestError($Exception) {
    $errorObject=$Exception
    while($errorObject -isnot [System.Data.SqlClient.SqlException] -and $errorObject.InnerException){$errorObject=$errorObject.InnerException}
    if($errorObject -isnot [System.Data.SqlClient.SqlException]){throw $errorObject}
    return [pscustomobject]@{
        Number=$errorObject.Number;Exception=$errorObject.ToString()
        Errors=@($errorObject.Errors | ForEach-Object {
            [pscustomobject]@{Number=$_.Number;Class=$_.Class;State=$_.State;Procedure=$_.Procedure;LineNumber=$_.LineNumber;Message=$_.Message}
        })
        InnerException=$(if($errorObject.InnerException){$errorObject.InnerException.ToString()}else{$null})
    }
}
