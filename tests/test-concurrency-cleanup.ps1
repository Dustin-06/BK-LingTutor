# Test vòng đời kết nối bằng mock, không ghi SQL/đổi power request.
$ErrorActionPreference='Stop'
$repoRoot=Split-Path $PSScriptRoot -Parent
$databaseName='CleanupMockOnly'
$tokens=$null;$parseErrors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'sql-concurrency-runner.ps1'),[ref]$tokens,[ref]$parseErrors)
$definition=$ast.Find({param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-Concurrent'},$true)
Invoke-Expression $definition.Extent.Text
function Set-Content {
    param([string]$LiteralPath,[string]$Encoding,[Parameter(ValueFromPipeline)]$Value)
    process { $script:traceWrites++;$script:lastTrace=[string]$Value }
}
function Open-Sql {
    param([string]$Database)
    $script:openCalls++
    if($script:openCalls -eq $script:failAt){throw "Mock connect failure $script:failAt"}
    $connection=[pscustomobject]@{Disposed=$false}
    $connection | Add-Member -MemberType ScriptMethod -Name Dispose -Value {$this.Disposed=$true}
    if($script:faultFirst){
        $connection | Add-Member -MemberType NoteProperty -Name ClientConnectionId -Value ([Guid]::NewGuid())
        $connection | Add-Member -MemberType ScriptMethod -Name CreateCommand -Value {
            $command=[pscustomobject]@{CommandText='';CommandTimeout=30}
            $command | Add-Member -MemberType ScriptMethod -Name ExecuteScalar -Value {return 33}
            $command | Add-Member -MemberType ScriptMethod -Name ExecuteNonQueryAsync -Value {
                return [Threading.Tasks.Task]::FromException([Exception]::new('ACTUAL FIRST COMMAND FAILURE'))
            }
            return $command
        }
    }
    $script:opened.Add($connection)
    return $connection
}
foreach($failure in 1,2,3){
    $script:failAt=$failure;$script:openCalls=0;$script:traceWrites=0
    $script:opened=[System.Collections.Generic.List[object]]::new()
    try {Test-Concurrent 'Mock acquisition failure' '' '' '';throw 'Expected connection failure was swallowed'}
    catch {if($_.Exception.Message -ne "Mock connect failure $failure"){throw}}
    if(@($script:opened | Where-Object {-not $_.Disposed}).Count){throw "Connection leaked when acquisition $failure failed"}
}
$script:faultFirst=$true;$script:failAt=99;$script:openCalls=0
$script:opened=[System.Collections.Generic.List[object]]::new()
function Invoke-Sql {param($Sql,[switch]$Scalar);return 0}
function Get-SqlTestConcurrencySnapshot {param($Connection,$SessionA,$SessionB,$TaskA,$TaskB,$Stage);return @{Stage=$Stage}}
try {Test-Concurrent 'Mock first command fault' '' '' '';throw 'Expected early task fault'}
catch {if($_.Exception.Message -notlike '*không quan sát được A*'){throw}}
if(-not $script:lastTrace.Contains('ACTUAL FIRST COMMAND FAILURE')){throw 'Early task exception was lost before barrier'}
Write-Host 'PASS acquisition cleanup and original early-task failure retained; no SQL or file writes'
