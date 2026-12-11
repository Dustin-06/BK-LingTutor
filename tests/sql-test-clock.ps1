# Chỉ được dot-source bởi runner trên DB test vừa tạo. Không ghép vào SQL nộp bài.
# Hàm đồng hồ không phải SP/hàm thống kê giả. Chỉ thay SYSUTCDATETIME trong
# bản SQL gửi tới DB test để default, trigger và câu lệnh cùng đọc một mốc UTC.
function Set-TestClock([string]$Utc = '', [switch]$Seed) {
    $expression = 'SYSUTCDATETIME()'
    if ($Utc) {
        $instant = [DateTimeOffset]::ParseExact($Utc, "yyyy-MM-dd'T'HH:mm:ss'Z'",
            [Globalization.CultureInfo]::InvariantCulture,
            [Globalization.DateTimeStyles]::AssumeUniversal)
        $literal = $instant.UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ss', [Globalization.CultureInfo]::InvariantCulture)
        $expression = "CONVERT(datetime2(7),'$literal')"
    }
    $script:clockFunction = if($Seed){'dbo.fn_SqlTestSeedClock()'}else{'dbo.fn_SqlTestClock()'}
    $functionName = $script:clockFunction.Replace('()','')
    $connection = Open-Sql $databaseName
    try {
        $command = $connection.CreateCommand()
        $command.CommandText = "CREATE FUNCTION $functionName() RETURNS datetime2(7) AS BEGIN RETURN $expression; END;"
        [void]$command.ExecuteNonQuery()
    } finally { $connection.Dispose() }
}

function ConvertTo-TestClock([string]$Sql) {
    if ($script:useTestClock) { return $Sql.Replace('SYSUTCDATETIME()', $script:clockFunction) }
    return $Sql
}

function Install-TestClockDefaults {
    $connection = Open-Sql $databaseName
    try {
        $command = $connection.CreateCommand()
        $command.CommandText = @'
SELECT SCHEMA_NAME(t.schema_id) AS SchemaName, t.name AS TableName,
 d.name AS ConstraintName, c.name AS ColumnName, d.definition
FROM sys.default_constraints d JOIN sys.tables t ON t.object_id=d.parent_object_id
JOIN sys.columns c ON c.object_id=t.object_id AND c.column_id=d.parent_column_id
WHERE c.system_type_id=42 AND (LOWER(d.definition) LIKE '%sysutcdatetime()%'
 OR d.definition LIKE '%fn_SqlTestSeedClock%');
'@
        $rows = [System.Data.DataTable]::new()
        $reader = $command.ExecuteReader()
        $rows.Load($reader)
        $reader.Dispose()
        foreach ($row in $rows.Rows) {
            # Tên lấy từ catalog DB test, vẫn quote đầy đủ identifier.
            $table = '[' + $row.SchemaName.Replace(']',']]') + '].[' + $row.TableName.Replace(']',']]') + ']'
            $constraint = '[' + $row.ConstraintName.Replace(']',']]') + ']'
            $column = '[' + $row.ColumnName.Replace(']',']]') + ']'
            $definition = [regex]::Replace($row.definition, '(?i)SYSUTCDATETIME\(\)', $script:clockFunction)
            $definition = $definition.Replace('[dbo].[fn_SqlTestSeedClock]()', $script:clockFunction).Replace('dbo.fn_SqlTestSeedClock()', $script:clockFunction)
            $command.CommandText = "BEGIN TRAN; ALTER TABLE $table DROP CONSTRAINT $constraint; ALTER TABLE $table ADD CONSTRAINT $constraint DEFAULT $definition FOR $column; COMMIT;"
            [void]$command.ExecuteNonQuery()
        }
    } finally { $connection.Dispose() }
}
