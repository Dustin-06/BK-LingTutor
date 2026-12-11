param([string]$Server = 'tcp:127.0.0.1,1433', [switch]$FullSchema,
    [Alias('TuanRef')][string]$PackageSqlRef = '609b3fb93c298ae98b7badfcb6c822259168774e',
    [Alias('VinhRef')][string]$MaterialsSqlRef = 'fe6011e4fa7489619068c74dd86a7012540a0a0e',
    [ValidateSet('Scheduling','PaymentIntegration')][string]$TestSuite = 'Scheduling')
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
$localDir = Join-Path $repoRoot '.local'
New-Item -ItemType Directory -Path $localDir -Force | Out-Null
$matrixFile=if($FullSchema){'sql-date-matrix-schema22.json'}else{'sql-date-matrix.json'}
if($TestSuite -eq 'PaymentIntegration'){$matrixFile=$matrixFile.Replace('.json','-payment.json')}
$matrixPath = Join-Path $localDir $matrixFile
@{Status='Running';StartedAt=(Get-Date).ToString('o');FullSchema=[bool]$FullSchema;TestSuite=$TestSuite;PackageSqlRef=$PackageSqlRef;MaterialsSqlRef=$MaterialsSqlRef} | ConvertTo-Json |
    Set-Content -LiteralPath $matrixPath -Encoding UTF8
. (Join-Path $PSScriptRoot 'sql-test-runtime.ps1')
$matrixLease=$null
try {
$PackageSqlRef=git -C $repoRoot rev-parse --verify "${PackageSqlRef}^{commit}"
if($LASTEXITCODE -ne 0){throw 'Không tìm thấy commit Tuấn cho matrix'}
$MaterialsSqlRef=git -C $repoRoot rev-parse --verify "${MaterialsSqlRef}^{commit}"
if($LASTEXITCODE -ne 0){throw 'Không tìm thấy commit Vinh cho matrix'}
$matrixLease=Start-SqlTestRuntime
$runs = [System.Collections.Generic.List[object]]::new()
$expectedSourceManifest=$null
# Ngày chuẩn bị, đầu/cuối ngày báo cáo VN và sau mọi hạn gói gốc.
$scenarios = @(
    @{Utc='2026-12-05T12:20:00Z';RawSeed=$true},
    @{Utc='2026-12-06T00:00:00Z';RawSeed=$true},
    @{Utc='2026-12-06T15:00:00Z';RawSeed=$true},
    @{Utc='2026-12-05T12:20:00Z';RawSeed=$false},
    @{Utc='2026-12-06T00:00:00Z';RawSeed=$false},
    @{Utc='2026-12-06T15:00:00Z';RawSeed=$false},
    @{Utc='2027-01-28T00:00:00Z';RawSeed=$false},
    @{Utc='';RawSeed=$false})
foreach ($scenario in $scenarios) {
    $clock = $scenario.Utc
    foreach ($rcsi in @($false,$true)) {
        $mode = if($rcsi){'rcsi'}else{'locking'}
        $label = if($clock){$clock.Replace('-','').Replace(':','')}else{'realtime'}
        if($scenario.RawSeed){$label+='-seed-scenario'}
        $schemaSuffix=if($FullSchema){'-schema22'}else{'-schema20'}
        $logPath = Join-Path $localDir "date-matrix-$label-$mode$schemaSuffix-$TestSuite.log"
        $arguments = @{Server=$Server;ReadCommittedSnapshot=$rcsi;AsOfUtc=$clock;SeedAtScenarioTime=$scenario.RawSeed;FullSchema=$FullSchema;PackageSqlRef=$PackageSqlRef;MaterialsSqlRef=$MaterialsSqlRef;TestSuite=$TestSuite}
        & (Join-Path $PSScriptRoot 'run-sql-tests.ps1') @arguments *> $logPath
        $clockSuffix=if($clock){'-asof-'+$clock.Replace('-','').Replace(':','')}else{''}
        $seedSuffix=if($scenario.RawSeed){'-seed-scenario'}else{''}
        $suiteSuffix=if($TestSuite -eq 'PaymentIntegration'){'-payment'}else{''}
        $resultName="sql-test-results-$mode$clockSuffix$seedSuffix$schemaSuffix$suiteSuffix.json"
        $result = Get-Content -LiteralPath (Join-Path $localDir $resultName) -Raw -Encoding UTF8 | ConvertFrom-Json
        # PowerShell mới tự đổi chuỗi ISO trong JSON thành DateTime.
        $actualClock = if($result.AsOfUtc -is [DateTime]) {
            $result.AsOfUtc.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture)
        } else { [string]$result.AsOfUtc }
        $result.AsOfUtc = $actualClock
        $actualSeedClock = if($result.SeedClockUtc -is [DateTime]) {
            $result.SeedClockUtc.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture)
        } else { [string]$result.SeedClockUtc }
        $result.SeedClockUtc = $actualSeedClock
        $expectedSeedMode = if($scenario.RawSeed){'ScenarioTime'}else{'HistoricalSnapshot'}
        $expectedSeedClock = if($scenario.RawSeed){$clock}else{'2026-11-29T03:00:00Z'}
        if ($result.References.Materials -ne $MaterialsSqlRef -or $result.References.Packages -ne $PackageSqlRef -or $result.TestSuite -ne $TestSuite -or $result.Status -ne 'Passed' -or $actualClock -ne $clock -or
            $result.SeedLoadMode -ne $expectedSeedMode -or $actualSeedClock -ne $expectedSeedClock -or
            [bool]$result.ReadCommittedSnapshot -ne $rcsi -or [bool]$result.FullSchema -ne [bool]$FullSchema -or $result.Failed -ne 0 -or
            @($result.Tests | Where-Object {-not $_.Passed}).Count -gt 0) {
            throw "Lượt $label/$mode chưa đạt. Xem $logPath"
        }
        if(-not $result.LocalSourceHashes){throw 'Evidence thiếu mã băm nguồn local'}
        $sourceManifest=($result.LocalSourceHashes.PSObject.Properties | Sort-Object Name | ForEach-Object {$_.Name+'='+$_.Value}) -join "`n"
        if($null -eq $expectedSourceManifest){$expectedSourceManifest=$sourceManifest}
        elseif($sourceManifest -cne $expectedSourceManifest){throw 'Nguồn local thay đổi giữa các lượt matrix'}
        $runs.Add($result)
        Write-Host "PASS matrix $label/$mode - $($result.Passed) ca - $($result.Database)"
    }
}
foreach($source in $result.LocalSourceHashes.PSObject.Properties){
    if((Get-FileHash -LiteralPath (Join-Path $repoRoot $source.Name) -Algorithm SHA256).Hash -ne $source.Value){throw "Nguồn local thay đổi trước khi tổng hợp: $($source.Name)"}
}
Stop-SqlTestRuntime $matrixLease
$matrixLease | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $localDir "runtime-$matrixFile") -Encoding UTF8
@{Status='Passed';CompletedAt=(Get-Date).ToString('o');FullSchema=[bool]$FullSchema;TestSuite=$TestSuite;PackageSqlRef=$PackageSqlRef;MaterialsSqlRef=$MaterialsSqlRef;Runs=$runs} |
    ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $matrixPath -Encoding UTF8
Write-Host "PASS toàn bộ $($runs.Count) lượt. Evidence: $matrixPath"
} catch {
    @{Status='Failed';CompletedAt=(Get-Date).ToString('o');FullSchema=[bool]$FullSchema;TestSuite=$TestSuite;PackageSqlRef=$PackageSqlRef;Error=$_.Exception.Message} | ConvertTo-Json | Set-Content -LiteralPath $matrixPath -Encoding UTF8
    throw
} finally {
    if($null -ne $matrixLease){Stop-SqlTestRuntime $matrixLease
    $matrixLease | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $localDir "runtime-$matrixFile") -Encoding UTF8
    }
}
