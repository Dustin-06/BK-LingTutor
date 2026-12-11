param([string]$Server = 'tcp:127.0.0.1,1433', [switch]$ReadCommittedSnapshot,
    [string]$AsOfUtc = '', [switch]$SeedAtScenarioTime, [switch]$FullSchema,
    [Alias('TuanRef')][string]$PackageSqlRef = '609b3fb93c298ae98b7badfcb6c822259168774e',
    [Alias('VinhRef')][string]$MaterialsSqlRef = 'fe6011e4fa7489619068c74dd86a7012540a0a0e',
    [ValidateSet('Scheduling','PaymentIntegration')][string]$TestSuite = 'Scheduling')
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
$evidenceDir = Join-Path $repoRoot '.local'
New-Item -ItemType Directory -Path $evidenceDir -Force | Out-Null
$commonEvidencePath=Join-Path $evidenceDir 'sql-test-results.json'
$modeEvidencePath=$null
$preflightEvidence=@{Status='Running';Stage='Preflight';Date=(Get-Date).ToString('o');TestSuite=$TestSuite;PackageSqlRef=$PackageSqlRef;MaterialsSqlRef=$MaterialsSqlRef;AsOfUtc=$AsOfUtc}
$preflightEvidence | ConvertTo-Json | Set-Content -LiteralPath $commonEvidencePath -Encoding UTF8
try {
if ($SeedAtScenarioTime -and -not $AsOfUtc) { throw 'SeedAtScenarioTime yêu cầu AsOfUtc để kiểm rõ thời điểm nạp seed.' }
if ($AsOfUtc) {
    $parsedClock = [DateTimeOffset]::ParseExact($AsOfUtc, "yyyy-MM-dd'T'HH:mm:ss'Z'",
        [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal)
    if ($parsedClock -lt [DateTimeOffset]'2026-11-29T03:00:00Z' -or $parsedClock -gt [DateTimeOffset]'9999-09-01T00:00:00Z') {
        throw 'AsOfUtc phải từ 2026-11-29T03:00:00Z đến 9999-09-01T00:00:00Z để giữ snapshot lịch sử và đủ khoảng DATEADD của fixture.'
    }
}
$clockMode = if ($AsOfUtc) { 'Simulated' } else { 'RealTime' }
$seedSnapshotUtc = '2026-11-29T03:00:00Z'
$seedLoadMode = if($SeedAtScenarioTime){'ScenarioTime'}else{'HistoricalSnapshot'}
$seedClockUtc = if($SeedAtScenarioTime){$AsOfUtc}else{$seedSnapshotUtc}
$script:useTestClock = $false
$databaseName = $null
$connectionText = "Server=$Server;Integrated Security=True;Encrypt=True;TrustServerCertificate=True;Application Name=BK LingTutor SQL Tests;"
$script:results = [System.Collections.Generic.List[object]]::new()
$mode = if($ReadCommittedSnapshot){'rcsi'}else{'locking'}
$clockSuffix = if($AsOfUtc){'-asof-' + $AsOfUtc.Replace('-','').Replace(':','')}else{''}
$seedSuffix = if($SeedAtScenarioTime){'-seed-scenario'}else{''}
$schemaSuffix=if($FullSchema){'-schema22'}else{'-schema20'}
$suiteSuffix=if($TestSuite -eq 'PaymentIntegration'){'-payment'}else{''}
$modeEvidencePath = Join-Path $evidenceDir ("sql-test-results-$mode$clockSuffix$seedSuffix$schemaSuffix$suiteSuffix.json")
$preflightEvidence | ConvertTo-Json | Set-Content -LiteralPath $modeEvidencePath -Encoding UTF8
# Chốt tệp nguồn thật của các thành viên, không sửa tệp nguồn hoặc literal ngày.
# Adapter đồng hồ chỉ tác động bản SQL gửi tới DB test mới, được ghi trong evidence.

# Các commit baseline có thể chứa đường dẫn trước lần chuẩn hóa tên.
$legacySqlPaths = @{
    'database/05_trg_cap_nhat_so_buoi_tieu_hao.sql' = 'database/05_triggers_derived.sql'
    'database/06_sp_tim_kiem_goi_chao_ban.sql' = 'database/06_sp_query_1.sql'
    'database/07_sp_thong_ke_doanh_thu_gia_su.sql' = 'database/2.3b_sp_query.sql'
    'database/08_fn_thu_nhap_thuc_nhan_gia_su.sql' = 'database/08_func_1.sql'
    'database/09_fn_danh_gia_tien_do_lo_trinh.sql' = 'database/09_func_2.sql'
    'database/10_test_thu_nhap_va_tien_do.sql' = 'database/10_demo_test_cases.sql'
    'database/01_ddl_lich_hoc.sql' = 'database/01_ddl_scheduling_khang.sql'
    'database/02_du_lieu_mau_lich_hoc.sql' = 'database/02_seed_scheduling_khang.sql'
    'database/04_trg_lich_hoc.sql' = 'database/04_triggers_scheduling_khang.sql'
    'database/04a_sp_doi_lich.sql' = 'database/04a_procedures_rescheduling_khang.sql'
    'database/04b_trg_lich_hoc_khi_van_hanh.sql' = 'database/04b_triggers_scheduling_runtime_khang.sql'
    'database/04c_sp_huy_buoi_hoc.sql' = 'database/04c_procedure_cancellation_khang.sql'
    'database/04d_trg_goi_va_sp_thanh_toan.sql' = 'database/04d_triggers_goi_giao_dich_Tuan.sql'
    'database/b09_b11_ddl_goi_va_giao_dich.sql' = 'database/B09_B11_ddl_Tuan.sql'
    'database/b09_b11_du_lieu_mau_goi_va_giao_dich.sql' = 'database/B09_B11_sample_data_Tuan.sql'
    'database/tests/test_tich_hop_goi_va_thanh_toan.sql' = 'database/tests/Tuan_SQL_integration.sql'
    'database/b01_b07_ddl_tai_khoan_va_ho_so.sql' = 'database/B01_B07_ddl_Duy.sql'
    'database/b01_b07_du_lieu_mau_tai_khoan_va_ho_so.sql' = 'database/B01_B07_sample_data_Duy.sql'
    'database/tests/test_tich_hop_tai_khoan_va_tim_goi.sql' = 'database/tests/Duy_SQL_integration.sql'
    'database/b14_b19_b22_ddl_danh_gia_tai_lieu_bai_tap.sql' = 'database/B14_B19_B22_ddl_Vinh.sql'
    'database/b14_b19_b22_demo_danh_gia_tai_lieu_bai_tap.sql' = 'database/B14_B19_B22_demo_Vinh.sql'
    'database/b14_b19_b22_du_lieu_mau_danh_gia_tai_lieu_bai_tap.sql' = 'database/B14_B19_B22_sample_data_Vinh.sql'
    'database/b14_b19_b22_trg_danh_gia_tai_lieu_bai_tap.sql' = 'database/B14_B19_B22_triggers_Vinh.sql'
    'database/tests/test_tich_hop_danh_gia_tai_lieu_bai_tap.sql' = 'database/tests/Vinh_SQL_integration.sql'
    'database/tests/test_quyen_chia_se_va_lan_nop.sql' = 'database/tests/Vinh_VR02_VR03.sql'
    'database/b16_b18_ddl_chu_de_tien_quyet_muc_hoc.sql' = 'database/B016_B018_MINH.sql'
    'database/b16_b18_du_lieu_mau_chu_de_tien_quyet_muc_hoc.sql' = 'database/B16_B18_sample_data_Minh.sql'
    'database/b16_b18_test_tien_quyet_va_ngon_ngu.sql' = 'database/B16_B18_test_Minh.sql'
    'database/b16_b18_trg_tien_quyet_va_ngon_ngu.sql' = 'database/B16_B18_trigger_Minh.sql'
    'database/b15_ddl_lo_trinh.sql' = 'database/B15_LO_TRINH_Tri.sql'
    'database/b15_du_lieu_mau_lo_trinh.sql' = 'database/B15_LO_TRINH_sample_Tri.sql'
}
function Resolve-RevisionSqlPath([string]$Revision, [string]$RelativePath) {
    git -C $repoRoot cat-file -e "${Revision}:$RelativePath" 2>$null
    if ($LASTEXITCODE -eq 0) { return $RelativePath }
    $legacyPath = $legacySqlPaths[$RelativePath]
    if ($legacyPath) {
        git -C $repoRoot cat-file -e "${Revision}:$legacyPath" 2>$null
        if ($LASTEXITCODE -eq 0) { return $legacyPath }
    }
    throw "Không tìm thấy $RelativePath tại $Revision"
}

$accountsSqlRef = 'c6df0158a504a13f0f62df5e32fe58b2ec85d682'
# Resolve một lần để evidence luôn ghi commit đầy đủ, kể cả khi truyền tên nhánh.
$packageSqlRef = git -C $repoRoot rev-parse --verify "${PackageSqlRef}^{commit}"
if ($LASTEXITCODE -ne 0) { throw 'Không tìm thấy commit Tuấn. Fetch nhánh trước khi chạy.' }
$paymentIntegration = $TestSuite -eq 'PaymentIntegration'
if ($paymentIntegration) {
    foreach ($path in @('database/04d_trg_goi_va_sp_thanh_toan.sql','database/03_sp_crud_goi_chao_ban.sql')) {
        $null = Resolve-RevisionSqlPath $packageSqlRef $path
    }
} elseif ($packageSqlRef -ne '609b3fb93c298ae98b7badfcb6c822259168774e') {
    throw 'Bộ Scheduling dùng baseline 609b3fb. Dùng -TestSuite PaymentIntegration để kiểm bản Tuấn có trigger thanh toán.'
}
$materialsSqlRef=git -C $repoRoot rev-parse --verify "${MaterialsSqlRef}^{commit}"
if($LASTEXITCODE -ne 0){throw 'Không tìm thấy commit Vinh.'}
Write-Host "Test suite: $TestSuite; package SQL commit: $packageSqlRef"
} catch {
    $preflightEvidence.Status='Failed'
    $preflightEvidence.Error=$_.Exception.Message
    $preflightEvidence | ConvertTo-Json | Set-Content -LiteralPath $commonEvidencePath -Encoding UTF8
    if($modeEvidencePath){$preflightEvidence | ConvertTo-Json | Set-Content -LiteralPath $modeEvidencePath -Encoding UTF8}
    throw
}
$curriculumSqlRef = '14cd5496ad0d887ce99d08d76de26dd29b800ba8'
$roadmapSqlRef = '281e3a2576d6d79df5951c1bb1a1f9773f7fcead'
$integrationScope = if($FullSchema){'22 actual tables; real Minh/Tri analytics installed; not full project acceptance'}else{'20 tables: 18 actual tables and 2 roadmap fixtures; not 22-table acceptance'}
. (Join-Path $PSScriptRoot 'sql-test-runtime.ps1')
$runtimeLease=$null
$runtimeEvidencePath=$null
# Vô hiệu kết quả cũ ngay khi bắt đầu. Nếu chạy lỗi giữa chừng, không được
# lấy lại JSON Passed của lần trước để báo cáo lần này thành công.
$started = @{Status='Running';Date=(Get-Date).ToString('o');Database=$databaseName;ReadCommittedSnapshot=[bool]$ReadCommittedSnapshot;ClockMode=$clockMode;AsOfUtc=$AsOfUtc;SeedLoadMode=$seedLoadMode;SeedClockUtc=$seedClockUtc;FullSchema=[bool]$FullSchema;Scope=$integrationScope;TestSuite=$TestSuite;PackageSqlRef=$packageSqlRef}
foreach($path in @((Join-Path $evidenceDir 'sql-test-results.json'),$modeEvidencePath)) {
    $started | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding UTF8
}
try {
$localSourceHashes=@{}
$sourcePaths=@('tests/run-sql-tests.ps1') + @(
    Get-ChildItem -LiteralPath (Join-Path $repoRoot 'tests') -Recurse -File | Where-Object {$_.Extension -in @('.ps1','.sql')} | ForEach-Object {[IO.Path]::GetRelativePath($repoRoot,$_.FullName).Replace('\','/')}
) + @(
    Get-ChildItem -LiteralPath (Join-Path $repoRoot 'database') -Filter '*.sql' -File | ForEach-Object {'database/'+$_.Name}
)
foreach($sourcePath in $sourcePaths){$localSourceHashes[$sourcePath]=(Get-FileHash -LiteralPath (Join-Path $repoRoot $sourcePath) -Algorithm SHA256).Hash}
$runtimeLease=Start-SqlTestRuntime

function Open-Sql([string]$Database) {
    $connection = [System.Data.SqlClient.SqlConnection]::new($connectionText + "Initial Catalog=$Database;")
    $connection.Open()
    return $connection
}
function Invoke-Sql([string]$Sql, [switch]$Scalar, [string]$Database = $databaseName,
    [switch]$SystemClock) {
    $connection = Open-Sql $Database
    try {
        $command = $connection.CreateCommand()
        $command.CommandText = if($SystemClock){$Sql}else{ConvertTo-TestClock $Sql}
        $command.CommandTimeout = 60
        if ($Scalar) { return $command.ExecuteScalar() }
        [void]$command.ExecuteNonQuery()
    } finally { $connection.Dispose() }
}
function Invoke-SqlFile([string]$RelativePath, [string]$GitRef = '') {
    $connection = Open-Sql $databaseName
    try {
        if ($GitRef) {
            $revisionPath = Resolve-RevisionSqlPath $GitRef $RelativePath
            $content = (git -C $repoRoot show "${GitRef}:$revisionPath") -join "`n"
            if ($LASTEXITCODE -ne 0) { throw "Không đọc được $RelativePath tại $GitRef" }
        } else { $content = Get-Content -LiteralPath (Join-Path $repoRoot $RelativePath) -Raw -Encoding UTF8 }
        foreach ($batch in [regex]::Split($content, '(?im)^\s*GO\s*(?:--[^\r\n]*)?$')) {
            if ([string]::IsNullOrWhiteSpace($batch)) { continue }
            $command = $connection.CreateCommand()
            $command.CommandTimeout = 60
            $command.CommandText = ConvertTo-TestClock $batch
            [void]$command.ExecuteNonQuery()
        }
    } finally { $connection.Dispose() }
}
function Test-Sql([string]$Name, [string]$Sql, [int]$ExpectedError = 0,
    [string]$ExpectedConstraint = '', [switch]$SystemClock) {
    $actualError = 0
    $message = ''
    try { Invoke-Sql $Sql -SystemClock:$SystemClock }
    catch {
        $exception = $_.Exception
        while ($exception -isnot [System.Data.SqlClient.SqlException] -and $null -ne $exception.InnerException) { $exception = $exception.InnerException }
        if ($exception -is [System.Data.SqlClient.SqlException]) { $actualError = $exception.Number }
        else { throw }
        $message = $exception.Message
    }
    $passed = $actualError -eq $ExpectedError -and
        ($ExpectedConstraint -eq '' -or $message.Contains($ExpectedConstraint))
    $script:results.Add([pscustomobject]@{Name=$Name; Passed=$passed; ExpectedError=$ExpectedError; ActualError=$actualError; ExpectedConstraint=$ExpectedConstraint; Message=$message})
    if (-not $passed) { throw "$Name failed. Expected SQL $ExpectedError ($ExpectedConstraint), got $actualError. $message" }
    Write-Host "PASS $Name (SQL error $actualError)"
}

. (Join-Path $PSScriptRoot 'sql-test-clock.ps1')
# Tạo database mới có tên riêng, không DROP/ALTER database của nhóm hoặc người dùng.
$databasePrefix = 'lingtutor_test_lich_hoc_' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff')
for ($attempt = 1; $attempt -le 99; $attempt++) {
    $candidate = '{0}_{1:00}' -f $databasePrefix, $attempt
    try {
        Invoke-Sql "CREATE DATABASE [$candidate];" -Database master
        $databaseName = $candidate
        break
    } catch {
        $cause = $_.Exception
        while ($cause -isnot [System.Data.SqlClient.SqlException] -and $null -ne $cause.InnerException) {
            $cause = $cause.InnerException
        }
        if ($cause -isnot [System.Data.SqlClient.SqlException] -or $cause.Number -ne 1801) { throw }
    }
}
if (!$databaseName) { throw 'Không tìm được tên database kiểm thử chưa dùng.' }
$runtimeEvidencePath = Join-Path $evidenceDir "runtime-$databaseName.json"
$started.Database = $databaseName
foreach ($path in @($commonEvidencePath, $modeEvidencePath)) {
    $started | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding UTF8
}
if ($ReadCommittedSnapshot) {
    Invoke-Sql "ALTER DATABASE [$databaseName] SET READ_COMMITTED_SNAPSHOT ON;" -Database master
}
Invoke-SqlFile 'database/b01_b07_ddl_tai_khoan_va_ho_so.sql' $accountsSqlRef
Invoke-SqlFile 'database/b01_b07_du_lieu_mau_tai_khoan_va_ho_so.sql' $accountsSqlRef
if($FullSchema) {
    Invoke-SqlFile 'database/b15_ddl_lo_trinh.sql' $roadmapSqlRef
    Invoke-SqlFile 'database/b16_b18_ddl_chu_de_tien_quyet_muc_hoc.sql' $curriculumSqlRef
} else { Invoke-SqlFile 'tests/sql/du_lieu_thu_lo_trinh.sql' }
Invoke-SqlFile 'database/b09_b11_ddl_goi_va_giao_dich.sql' $packageSqlRef
Invoke-SqlFile 'database/01_ddl_lich_hoc.sql'
Invoke-SqlFile 'database/b14_b19_b22_ddl_danh_gia_tai_lieu_bai_tap.sql' $materialsSqlRef
# Kiểm default của DDL nguồn trước khi lắp đồng hồ chỉ dành cho test.
Test-Sql 'DDL nguồn dùng default UTC thật trước khi lắp đồng hồ test' @'
IF EXISTS(SELECT 1 FROM sys.default_constraints WHERE LOWER(definition) LIKE '%sysdatetime()%')
 THROW 51999,'Default nguon chua doi UTC',1;
IF NOT EXISTS(SELECT 1 FROM sys.default_constraints WHERE name='DF_BuoiHoc_ThoiDiemDat'
 AND LOWER(definition) LIKE '%sysutcdatetime()%') THROW 51999,'Default B12 nguon khong dung UTC',1;
'@
Set-TestClock $seedClockUtc -Seed
Install-TestClockDefaults
$script:useTestClock = $true
Invoke-SqlFile 'database/04_trg_lich_hoc.sql'
Invoke-SqlFile 'database/b14_b19_b22_trg_danh_gia_tai_lieu_bai_tap.sql' $materialsSqlRef
Invoke-SqlFile 'database/05_trg_cap_nhat_so_buoi_tieu_hao.sql' $materialsSqlRef
if($paymentIntegration) {
    Invoke-SqlFile 'database/04d_trg_goi_va_sp_thanh_toan.sql' $packageSqlRef
    Invoke-SqlFile 'database/03_sp_crud_goi_chao_ban.sql' $packageSqlRef
}
Invoke-SqlFile 'database/b09_b11_du_lieu_mau_goi_va_giao_dich.sql' $packageSqlRef
if($FullSchema) {
    Invoke-SqlFile 'database/b15_du_lieu_mau_lo_trinh.sql' $roadmapSqlRef
    Invoke-SqlFile 'database/b16_b18_trg_tien_quyet_va_ngon_ngu.sql' $curriculumSqlRef
    Invoke-SqlFile 'database/b16_b18_du_lieu_mau_chu_de_tien_quyet_muc_hoc.sql' $curriculumSqlRef
}
Invoke-SqlFile 'database/02_du_lieu_mau_lich_hoc.sql'
Invoke-SqlFile 'database/b14_b19_b22_du_lieu_mau_danh_gia_tai_lieu_bai_tap.sql' $materialsSqlRef
Invoke-Sql "INSERT dbo.KHUNG_GIO_RANH VALUES ('V_HIST','2026-01-01T00:00:00','ND005');"
# Q04: RB03 chỉ cài sau khi nạp lịch sử. Mọi lỗi đều dừng runner.
Invoke-SqlFile 'database/04b_trg_lich_hoc_khi_van_hanh.sql'
Invoke-SqlFile 'database/04a_sp_doi_lich.sql'
Invoke-SqlFile 'database/04c_sp_huy_buoi_hoc.sql'

Test-Sql 'Nạp 16 khung, 14 buổi và 5 biên bản' @'
IF (SELECT COUNT(*) FROM dbo.KHUNG_GIO_RANH WHERE MaKhungGio LIKE 'KG%') <> 16 THROW 51999, 'Sai so khung', 1;
IF (SELECT COUNT(*) FROM dbo.BUOI_HOC) <> 14 THROW 51999, 'Sai so buoi', 1;
IF (SELECT COUNT(*) FROM dbo.BIEN_BAN_BUOI_HOC) <> 5 THROW 51999, 'Sai so bien ban', 1;
IF (SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM004') <> '2026-12-25T03:18:00'
    THROW 51999, 'Seed khong cong 7 ngay', 1;
'@

# Seed là snapshot lịch sử. Các ca vận hành lấy giờ thật hoặc giờ mô phỏng.
. (Join-Path $PSScriptRoot 'sql-seed-contract.ps1')
Set-TestClock $AsOfUtc
Install-TestClockDefaults
Invoke-SqlFile 'database/04_trg_lich_hoc.sql'
Invoke-SqlFile 'database/b14_b19_b22_trg_danh_gia_tai_lieu_bai_tap.sql' $materialsSqlRef
Invoke-SqlFile 'database/05_trg_cap_nhat_so_buoi_tieu_hao.sql' $materialsSqlRef
Invoke-SqlFile 'database/04b_trg_lich_hoc_khi_van_hanh.sql'
Invoke-SqlFile 'database/04a_sp_doi_lich.sql'
Invoke-SqlFile 'database/04c_sp_huy_buoi_hoc.sql'
if($paymentIntegration) {
    Invoke-SqlFile 'database/04d_trg_goi_va_sp_thanh_toan.sql' $packageSqlRef
    Invoke-SqlFile 'database/03_sp_crud_goi_chao_ban.sql' $packageSqlRef
}
$clockAssertion = if($AsOfUtc) {
    "IF dbo.fn_SqlTestClock() <> CONVERT(datetime2(7),'$($AsOfUtc.TrimEnd('Z'))') THROW 51999,'Dong ho mo phong sai',1;"
} else {
    "IF ABS(DATEDIFF(SECOND,dbo.fn_SqlTestClock(),SYSUTCDATETIME()))>1 THROW 51999,'Dong ho khong phai UTC thuc',1;"
}
Test-Sql 'Đồng hồ SQL đúng mốc kịch bản và không còn default/module dùng đồng hồ seed' ($clockAssertion + @'
IF EXISTS(SELECT 1 FROM sys.default_constraints WHERE definition LIKE '%fn_SqlTestSeedClock%')
 OR EXISTS(SELECT 1 FROM sys.sql_modules WHERE object_id<>OBJECT_ID('dbo.fn_SqlTestSeedClock')
 AND definition LIKE '%fn_SqlTestSeedClock%') THROW 51999,'Con tham chieu dong ho seed',1;
'@) -SystemClock
if($paymentIntegration) {
    . (Join-Path $PSScriptRoot 'sql-payment-integration.ps1')
} else {
Invoke-SqlFile 'tests/sql/du_lieu_thu_lich_hoc_tuong_doi.sql'
Test-Sql 'Fixture vận hành có khung tương lai, gói còn hạn và gói hết hạn đúng ý định' @'
IF (SELECT COUNT(*) FROM dbo.KHUNG_GIO_RANH WHERE MaKhungGio IN ('TC_FREE1','TC_FREE2')
 AND ThoiDiemBatDau>=DATEADD(HOUR,2,SYSUTCDATETIME()))<>2
 THROW 51999,'Fixture khung khong o tuong lai',1;
IF NOT EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM001'
 AND ThoiDiemHetHanHienHanh>DATEADD(DAY,65,SYSUTCDATETIME()))
 OR NOT EXISTS(SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM007'
 AND ThoiDiemHetHanHienHanh<SYSUTCDATETIME())
 THROW 51999,'Fixture han goi sai',1;
IF NOT EXISTS(SELECT 1 FROM sys.default_constraints WHERE name='DF_BuoiHoc_ThoiDiemDat'
 AND definition LIKE '%fn_SqlTestClock%') THROW 51999,'Default va trigger khac dong ho',1;
'@

# Kiểm thử các ràng buộc khai báo theo NORMALIZATION.MD, giữ nguyên số bảng.
Test-Sql 'B08 chặn hai mã khung cùng gia sư và thời điểm bắt đầu' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH (MaKhungGio,ThoiDiemBatDau,MaGiaSu)
SELECT 'TC_DUP_SLOT',ThoiDiemBatDau,MaGiaSu FROM dbo.KHUNG_GIO_RANH WHERE MaKhungGio='KG006';
ROLLBACK;
'@ 2627 'UQ_KhungGioRanh_GiaSu_BatDau'
Test-Sql 'B08 vẫn cho hai gia sư khác nhau cùng giờ bắt đầu' @'
BEGIN TRAN;
DECLARE @t datetime2(0)=DATEADD(DAY,30,SYSUTCDATETIME());
INSERT dbo.KHUNG_GIO_RANH VALUES ('TC_SAME_A',@t,'ND003'),('TC_SAME_B',@t,'ND005');
ROLLBACK;
'@
Test-Sql 'FK ghép chặn sửa chủ gói đã được buổi học tham chiếu' @'
BEGIN TRAN;
UPDATE dbo.GOI_DA_MUA SET MaHocVien='ND008' WHERE MaGoiDaMua='GDM001';
ROLLBACK;
'@ 547 'FK_BuoiHoc_Goi_HocVien'
Test-Sql 'FK ghép không cấm sửa chủ gói chưa có buổi tham chiếu' @'
BEGIN TRAN;
UPDATE dbo.GOI_DA_MUA SET MaHocVien='ND008' WHERE MaGoiDaMua='GDM008';
ROLLBACK;
'@
Test-Sql 'FK ghép chặn đổi học viên của buổi sang sai chủ gói' @'
BEGIN TRAN;
UPDATE dbo.BUOI_HOC SET MaHocVien='ND008' WHERE MaBuoiHoc='BH006';
ROLLBACK;
'@ 547 'FK_BuoiHoc_Goi_HocVien'
Test-Sql 'FK ghép chặn UPDATE nhiều gói và không lưu dở một phần' @'
BEGIN TRAN;
UPDATE dbo.GOI_DA_MUA SET MaHocVien='ND008' WHERE MaGoiDaMua IN ('GDM001','GDM008');
ROLLBACK;
'@ 547 'FK_BuoiHoc_Goi_HocVien'
Test-Sql 'UPDATE sai chủ không làm lệch dữ liệu sau rollback' @'
IF EXISTS (SELECT 1 FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua IN ('GDM001','GDM008') AND MaHocVien<>'ND001')
    THROW 51999,'Sot cap nhat sau khi FK tu choi',1;
'@
Test-Sql 'B08 UPDATE khung chưa dùng sang giờ trùng cũng bị UNIQUE chặn' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES
('TC_UQ_A',DATEADD(DAY,35,SYSUTCDATETIME()),'ND005'),
('TC_UQ_B',DATEADD(HOUR,2,DATEADD(DAY,35,SYSUTCDATETIME())),'ND005');
UPDATE dbo.KHUNG_GIO_RANH SET ThoiDiemBatDau=(SELECT ThoiDiemBatDau FROM dbo.KHUNG_GIO_RANH WHERE MaKhungGio='TC_UQ_A') WHERE MaKhungGio='TC_UQ_B';
ROLLBACK;
'@ 2627 'UQ_KhungGioRanh_GiaSu_BatDau'
Test-Sql 'FK ghép không làm mất hai buổi thử khác học viên, cùng không dùng gói' @'
BEGIN TRAN;
INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
VALUES (N'https://example.org/room/test','TC_NULL1',N'HocThu',N'DaDat','ND006','TC_FREE1',NULL),
       (N'https://example.org/room/test','TC_NULL2',N'HocThu',N'DaDat','ND008','TC_FREE2',NULL);
ROLLBACK;
'@
Test-Sql 'FK ghép đúng thứ tự cột, được bật và đã kiểm dữ liệu' @'
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys f
    JOIN sys.foreign_key_columns c1 ON c1.constraint_object_id=f.object_id AND c1.constraint_column_id=1
    JOIN sys.foreign_key_columns c2 ON c2.constraint_object_id=f.object_id AND c2.constraint_column_id=2
    WHERE f.name=N'FK_BuoiHoc_Goi_HocVien' AND f.is_disabled=0 AND f.is_not_trusted=0
      AND OBJECT_NAME(f.parent_object_id)=N'BUOI_HOC'
      AND OBJECT_NAME(f.referenced_object_id)=N'GOI_DA_MUA'
      AND COL_NAME(c1.parent_object_id,c1.parent_column_id)=N'MaGoiDaMua'
      AND COL_NAME(c1.referenced_object_id,c1.referenced_column_id)=N'MaGoiDaMua'
      AND COL_NAME(c2.parent_object_id,c2.parent_column_id)=N'MaHocVien'
      AND COL_NAME(c2.referenced_object_id,c2.referenced_column_id)=N'MaHocVien')
    THROW 51999,'FK ghep chua duoc khai bao/kiem chung dung',1;
'@

$base = "DATEADD(HOUR,19,CONVERT(datetime2(0),DATEADD(DAY,3,CONVERT(date,SYSUTCDATETIME()))))"
$slots = @"
DECLARE @t datetime2(0)=$base;
INSERT dbo.KHUNG_GIO_RANH VALUES
('TC_A',@t,'ND002'), ('TC_B',DATEADD(MINUTE,50,@t),'ND003'),
('TC_C',DATEADD(MINUTE,30,@t),'ND001'), ('TC_D',DATEADD(MINUTE,120,@t),'ND002'),
('TC_E',DATEADD(HOUR,5,@t),'ND003'), ('TC_F',DATEADD(HOUR,6,@t),'ND004');
"@
$first = "INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio) VALUES (N'https://example.org/room/test','TC_1',N'HocThu',N'DaDat','ND001','TC_A');"
Test-Sql 'RB01 không tự đặt buổi với chính mình' "BEGIN TRAN; $slots INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio) VALUES (N'https://example.org/room/test','TC_SELF',N'HocThu',N'DaDat','ND002','TC_A'); ROLLBACK;" 51001
Test-Sql 'Ca01 tiếp giáp 19:00-19:50 và 19:50-20:40' "BEGIN TRAN; $slots $first INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio) VALUES (N'https://example.org/room/test','TC_2',N'HocThu',N'DaDat','ND001','TC_B'); ROLLBACK;"
Test-Sql 'Ca01 trùng vai trò học và dạy' "BEGIN TRAN; $slots $first INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio) VALUES (N'https://example.org/room/test','TC_2',N'HocThu',N'DaDat','ND006','TC_C'); ROLLBACK;" 51002
Test-Sql 'Ca02 hai dòng giao giờ trong một INSERT' "BEGIN TRAN; $slots INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio) VALUES (N'https://example.org/room/test','TC_1',N'HocThu',N'DaDat','ND001','TC_A'),(N'https://example.org/room/test','TC_2',N'HocThu',N'DaDat','ND006','TC_C'); ROLLBACK;" 51002
Test-Sql 'Ca02 không sót dòng sau lệnh bị từ chối' "IF EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc LIKE 'TC[_]%') THROW 51999,'Sot dong sau rollback',1;"
Test-Sql 'Một khung chỉ có một buổi còn hiệu lực' "BEGIN TRAN; $slots $first INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio) VALUES (N'https://example.org/room/test','TC_2',N'HocThu',N'DaDat','ND006','TC_A'); ROLLBACK;" 51002
Test-Sql 'UPDATE nhiều dòng cũng bắt lịch giao nhau' "BEGIN TRAN; $slots $first INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio) VALUES (N'https://example.org/room/test','TC_2',N'HocThu',N'DaDat','ND006','TC_B'); UPDATE dbo.BUOI_HOC SET MaKhungGio='TC_A' WHERE MaBuoiHoc IN ('TC_1','TC_2'); ROLLBACK;" 51002
Test-Sql 'Khung có lịch sử hủy vẫn đặt lại được' "BEGIN TRAN; $slots INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,ThoiDiemYeuCau) VALUES (N'https://example.org/room/test','TC_0',N'HocThu',N'DaHuyHV','ND006','TC_A',DATEADD(HOUR,-25,@t)); $first ROLLBACK;"
Test-Sql 'Học thử không dùng gói - CHECK' "BEGIN TRAN; INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua) VALUES (N'https://example.org/room/test','TC_TRIAL',N'HocThu',N'DaDat','ND001','KG015','GDM001'); ROLLBACK;" 547 'CK_BuoiHoc_GoiTheoLoai'
Test-Sql 'Buổi chính thức bắt buộc có gói - CHECK' "BEGIN TRAN; INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio) VALUES (N'https://example.org/room/test','TC_NOPKG',N'HocChinhThuc',N'DaDat','ND001','KG015'); ROLLBACK;" 547 'CK_BuoiHoc_GoiTheoLoai'
Test-Sql 'Thiếu bộ thông tin đề nghị đổi lịch - CHECK' "BEGIN TRAN; UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'YeuCauDoiLich' WHERE MaBuoiHoc='BH006'; ROLLBACK;" 547 'CK_BuoiHoc_ThongTinDoiLich'
Test-Sql 'Đề nghị trùng khung hiện tại - CHECK' "BEGIN TRAN; UPDATE dbo.BUOI_HOC SET MaKhungGioDeNghi=MaKhungGio WHERE MaBuoiHoc='BH014'; ROLLBACK;" 547 'CK_BuoiHoc_KhungGioDeNghi'
Test-Sql 'Ràng buộc FK học viên' "BEGIN TRAN; INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio) VALUES (N'https://example.org/room/test','TC_FK',N'HocThu',N'DaDat','KHONG_TON_TAI','KG015'); ROLLBACK;" 547 'FK_BuoiHoc_HocVien'
Test-Sql 'RB04 sai chủ gói bị FK ghép chặn trước AFTER trigger' "BEGIN TRAN; INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua) VALUES (N'https://example.org/room/test','TC_OWNER',N'HocChinhThuc',N'DaDat','ND008','KG015','GDM001'); ROLLBACK;" 547 'FK_BuoiHoc_Goi_HocVien'
Test-Sql 'RB04 khác gia sư của gói' "BEGIN TRAN; $slots INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua) VALUES (N'https://example.org/room/test','TC_TUTOR',N'HocChinhThuc',N'DaDat','ND001','TC_E','GDM001'); ROLLBACK;" 51004
Test-Sql 'RB04 gói chưa thanh toán' "BEGIN TRAN; $slots INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua) VALUES (N'https://example.org/room/test','TC_UNPAID',N'HocChinhThuc',N'DaDat','ND001','TC_E','GDM008'); ROLLBACK;" 51005
Test-Sql 'Ca08 gói hết hạn nhưng vẫn còn lượt' "BEGIN TRAN; UPDATE dbo.GOI_DA_MUA SET ThoiDiemHetHanHienHanh=DATEADD(DAY,-1,SYSUTCDATETIME()) WHERE MaGoiDaMua='GDM007'; $slots INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua) VALUES (N'https://example.org/room/test','TC_EXPIRED',N'HocChinhThuc',N'DaDat','ND008','TC_F','GDM007'); ROLLBACK;" 51005
Test-Sql 'RB04 không phụ thuộc giá trị bộ đếm dẫn xuất' "BEGIN TRAN; UPDATE dbo.GOI_DA_MUA SET SoBuoiDaTieuHao=SoBuoiDaMua WHERE MaGoiDaMua='GDM001'; INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua) VALUES (N'https://example.org/room/test','TC_COUNTER',N'HocChinhThuc',N'DaDat','ND001','TC_FREE1','GDM001'); ROLLBACK;"
Test-Sql 'Ca07 lượt cuối thành công, lượt tiếp bị chặn' @'
BEGIN TRAN;
UPDATE dbo.GOI_DA_MUA SET SoBuoiDaMua=4 WHERE MaGoiDaMua='GDM001';
INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
VALUES (N'https://example.org/room/test','TC_LAST1',N'HocChinhThuc',N'DaDat','ND001','TC_FREE1','GDM001');
IF (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaBuoiHoc='TC_LAST1')<>1 THROW 51999,'Luot cuoi that bai',1;
INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
VALUES (N'https://example.org/room/test','TC_LAST2',N'HocChinhThuc',N'DaDat','ND001','TC_FREE2','GDM001');
ROLLBACK;
'@ 51006
Test-Sql 'Gói hết hạn vẫn cho sửa ghi chú của buổi cũ' "BEGIN TRAN; UPDATE dbo.GOI_DA_MUA SET ThoiDiemHetHanHienHanh=DATEADD(DAY,-1,SYSUTCDATETIME()) WHERE MaGoiDaMua='GDM001'; UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=N'Bổ sung ghi chú' WHERE MaBuoiHoc='BH006'; ROLLBACK;"
Test-Sql 'Gói hết hạn vẫn xác nhận kết quả buổi đã diễn ra' "BEGIN TRAN; UPDATE dbo.GOI_DA_MUA SET ThoiDiemHetHanHienHanh=DATEADD(DAY,-1,SYSUTCDATETIME()) WHERE MaGoiDaMua='GDM004'; UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'HoanThanh' WHERE MaBuoiHoc='BH008'; ROLLBACK;"
Test-Sql 'Không xác nhận hoàn thành trước giờ kết thúc' @'
BEGIN TRAN;
INSERT dbo.KHUNG_GIO_RANH VALUES ('TC_FUTURE',DATEADD(DAY,60,SYSUTCDATETIME()),'ND005');
INSERT dbo.BUOI_HOC(URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
 VALUES (N'https://example.org/room/test','TC_FUTURE',N'HocThu',N'DaDat','ND006','TC_FUTURE');
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'HoanThanh' WHERE MaBuoiHoc='TC_FUTURE';
ROLLBACK;
'@ 51012
Test-Sql 'Ca11 hủy trước đúng 24 giờ' "BEGIN TRAN; $slots INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,ThoiDiemYeuCau) VALUES (N'https://example.org/room/test','TC_24',N'HocThu',N'DaHuyHV','ND001','TC_A',DATEADD(HOUR,-24,@t)); ROLLBACK;"
Test-Sql 'Ca11 thiếu một giây không được xếp hủy sớm' "BEGIN TRAN; $slots INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,ThoiDiemYeuCau) VALUES (N'https://example.org/room/test','TC_235959',N'HocThu',N'DaHuyHV','ND001','TC_A',DATEADD(SECOND,1,DATEADD(HOUR,-24,@t))); ROLLBACK;" 51007
Test-Sql 'Ca11 hủy muộn trước 23 giờ 59 phút' "BEGIN TRAN; $slots INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,ThoiDiemYeuCau) VALUES (N'https://example.org/room/test','TC_LATE',N'HocThu',N'DaHuyHVMuon','ND001','TC_A',DATEADD(MINUTE,1,DATEADD(HOUR,-24,@t))); ROLLBACK;"
Test-Sql 'Hủy sau khi bắt đầu bị chặn' "BEGIN TRAN; $slots INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,ThoiDiemYeuCau) VALUES (N'https://example.org/room/test','TC_AFTER',N'HocThu',N'DaHuyHVMuon','ND001','TC_A',@t); ROLLBACK;" 51007
Test-Sql 'Ca10 sửa lý do không cộng thêm 7 ngày' @'
BEGIN TRAN;
DECLARE @han datetime2(0)=(SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM004');
UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=N'Bổ sung lý do' WHERE MaBuoiHoc='BH011';
IF (SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM004')<>@han THROW 51999,'Cong han lap',1;
ROLLBACK;
'@
Test-Sql 'Không mở lại buổi đã hủy để cộng hạn lần hai' "BEGIN TRAN; UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'DaDat' WHERE MaBuoiHoc='BH011'; ROLLBACK;" 51010
Test-Sql 'Ca10 hai lần gia sư hủy cùng gói trong một UPDATE cộng 14 ngày' @"
BEGIN TRAN;
$slots
DECLARE @han datetime2(0)=(SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM001');
INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
VALUES (N'https://example.org/room/test','TC_GS1',N'HocChinhThuc',N'DaDat','ND001','TC_A','GDM001'),(N'https://example.org/room/test','TC_GS2',N'HocChinhThuc',N'DaDat','ND001','TC_D','GDM001');
UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'DaHuyGS',ThoiDiemYeuCau=SYSUTCDATETIME(),LyDoDoiHuy=N'Gia sư xin hủy' WHERE MaBuoiHoc IN ('TC_GS1','TC_GS2');
IF (SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM001')<>DATEADD(DAY,14,@han) THROW 51999,'Cong 14 ngay sai',1;
UPDATE dbo.BUOI_HOC SET LyDoDoiHuy=N'Bổ sung lý do' WHERE MaBuoiHoc IN ('TC_GS1','TC_GS2');
IF (SELECT ThoiDiemHetHanHienHanh FROM dbo.GOI_DA_MUA WHERE MaGoiDaMua='GDM001')<>DATEADD(DAY,14,@han) THROW 51999,'Cong han lap',1;
ROLLBACK;
"@
Test-Sql 'Không chuyển sang gói khác cùng chủ trong lúc hủy để cộng hạn sai gói' "BEGIN TRAN; UPDATE dbo.BUOI_HOC SET TrangThaiBuoiHoc=N'DaHuyGS',MaGoiDaMua='GDM008',ThoiDiemYeuCau=SYSUTCDATETIME(),LyDoDoiHuy=N'Gia sư xin hủy' WHERE MaBuoiHoc='BH006'; ROLLBACK;" 51013
Test-Sql 'Không sửa khung đã dùng để né kiểm tra lịch' "BEGIN TRAN; UPDATE dbo.KHUNG_GIO_RANH SET ThoiDiemBatDau=DATEADD(DAY,10,ThoiDiemBatDau) WHERE MaKhungGio='KG006'; ROLLBACK;" 51014
Test-Sql 'Không chuyển lịch trực tiếp khi chưa có đề nghị' "BEGIN TRAN; UPDATE dbo.BUOI_HOC SET MaKhungGio='KG015' WHERE MaBuoiHoc='BH006'; ROLLBACK;" 51008
Test-Sql 'RB08 khung đề nghị phải cùng gia sư' "BEGIN TRAN; UPDATE dbo.BUOI_HOC SET MaKhungGioDeNghi='KG008' WHERE MaBuoiHoc='BH014'; ROLLBACK;" 51008
Test-Sql 'RB08 người đề nghị phải tham gia buổi' "BEGIN TRAN; UPDATE dbo.BUOI_HOC SET MaNguoiYeuCauDoi='ND004' WHERE MaBuoiHoc='BH014'; ROLLBACK;" 51008
Test-Sql 'RB09 một buổi tối đa một biên bản - UNIQUE' "BEGIN TRAN; INSERT dbo.BIEN_BAN_BUOI_HOC VALUES ('TC_BB','BH001',N'Nội dung',N'Nhận xét',N'Luyện tập',SYSUTCDATETIME()); ROLLBACK;" 2627 'UQ_BienBanBuoiHoc_MaBuoiHoc'
Test-Sql 'RB09 biên bản bắt buộc gắn một buổi - NOT NULL' "BEGIN TRAN; INSERT dbo.BIEN_BAN_BUOI_HOC VALUES ('TC_BB',NULL,N'Nội dung',N'Nhận xét',N'Luyện tập',SYSUTCDATETIME()); ROLLBACK;" 515
Test-Sql 'RB09 không lập biên bản cho buổi chưa hoàn thành' "BEGIN TRAN; INSERT dbo.BIEN_BAN_BUOI_HOC VALUES ('TC_BB','BH006',N'Nội dung',N'Nhận xét',N'Luyện tập',SYSUTCDATETIME()); ROLLBACK;" 51011
Test-Sql 'RB09 không ghi thời điểm trước khi kết thúc' "BEGIN TRAN; UPDATE dbo.BIEN_BAN_BUOI_HOC SET ThoiDiemLap='2026-11-21T12:49:59' WHERE MaBienBan='BB001'; ROLLBACK;" 51011

# Dữ liệu riêng cho duyệt đổi lịch cần tồn tại qua các kết nối để chứng minh rollback.
Invoke-Sql @"
DECLARE @t datetime2(0)=DATEADD(DAY,1,$base);
INSERT dbo.KHUNG_GIO_RANH VALUES ('TC_OLD',@t,'ND002'),('TC_NEW',DATEADD(HOUR,2,@t),'ND002');
INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
VALUES (N'https://example.org/room/test','TC_MOVE',N'HocChinhThuc',N'DaDat','ND001','TC_OLD','GDM001');
EXEC dbo.sp_TaoYeuCauDoiLich 'TC_MOVE','ND001','TC_NEW',N'Xin đổi lịch';
"@
Test-Sql 'RB08 chờ duyệt vẫn giữ lịch cũ' "IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='TC_MOVE' AND MaKhungGio='TC_OLD' AND MaKhungGioDeNghi='TC_NEW') THROW 51999,'Chuyen lich qua som',1;"
Test-Sql 'Ca05 người gửi không được tự duyệt' "EXEC dbo.sp_DuyetYeuCauDoiLich 'TC_MOVE','ND001',1;" 51023
Test-Sql 'Ca05 người ngoài không được duyệt' "EXEC dbo.sp_DuyetYeuCauDoiLich 'TC_MOVE','ND004',1;" 51023
Test-Sql 'Ca05 bên còn lại duyệt và xóa đủ ba thông tin chờ' @'
EXEC dbo.sp_DuyetYeuCauDoiLich 'TC_MOVE','ND002',1;
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='TC_MOVE' AND MaKhungGio='TC_NEW'
 AND TrangThaiBuoiHoc=N'DaDat' AND MaKhungGioDeNghi IS NULL AND MaNguoiYeuCauDoi IS NULL AND ThoiDiemYeuCau IS NULL)
 THROW 51999,'Duyet doi lich sai',1;
IF (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaBuoiHoc='TC_MOVE')<>1 THROW 51999,'Tao them buoi',1;
'@
Invoke-Sql @"
DECLARE @t datetime2(0)=DATEADD(DAY,6,$base);
INSERT dbo.KHUNG_GIO_RANH VALUES ('TC_OLD2',@t,'ND002'),('TC_NEW2',DATEADD(HOUR,2,@t),'ND002');
INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio,MaGoiDaMua)
VALUES (N'https://example.org/room/test','TC_MOVE2',N'HocChinhThuc',N'DaDat','ND001','TC_OLD2','GDM001');
EXEC dbo.sp_TaoYeuCauDoiLich 'TC_MOVE2','ND001','TC_NEW2',N'Xin đổi lịch';
INSERT dbo.BUOI_HOC (URLPhongHoc,MaBuoiHoc,LoaiBuoiHoc,TrangThaiBuoiHoc,MaHocVien,MaKhungGio)
VALUES (N'https://example.org/room/test','TC_TAKEN',N'HocThu',N'DaDat','ND008','TC_NEW2');
"@
Test-Sql 'Ca06 người khác đặt khung đề nghị trước khi duyệt' "EXEC dbo.sp_DuyetYeuCauDoiLich 'TC_MOVE2','ND002',1;" 51002
Test-Sql 'Ca06 duyệt thất bại giữ nguyên lịch và số buổi' @'
IF NOT EXISTS(SELECT 1 FROM dbo.BUOI_HOC WHERE MaBuoiHoc='TC_MOVE2' AND MaKhungGio='TC_OLD2' AND TrangThaiBuoiHoc=N'YeuCauDoiLich')
 THROW 51999,'Mat lich cu khi duyet that bai',1;
IF (SELECT COUNT(*) FROM dbo.BUOI_HOC WHERE MaGoiDaMua='GDM001' AND TrangThaiBuoiHoc IN (N'DaDat',N'YeuCauDoiLich',N'HoanThanh',N'DaHuyHVMuon',N'HocVienVangMat'))<>5
 THROW 51999,'Sai so buoi trong goi sau doi lich',1;
'@

. (Join-Path $PSScriptRoot 'sql-scheduling-integration.ps1')
. (Join-Path $PSScriptRoot 'sql-account-status.ps1')
. (Join-Path $PSScriptRoot 'sql-concurrency.ps1')
. (Join-Path $PSScriptRoot 'sql-runtime-regressions.ps1')
. (Join-Path $PSScriptRoot 'sql-materials-and-submissions-regressions.ps1')
. (Join-Path $PSScriptRoot 'sql-diagnostic-regressions.ps1')
}
if($FullSchema) {
    Invoke-SqlFile 'database/06_sp_tim_kiem_goi_chao_ban.sql' $accountsSqlRef
    Invoke-SqlFile 'database/07_sp_thong_ke_doanh_thu_gia_su.sql' $curriculumSqlRef
    Invoke-SqlFile 'database/08_fn_thu_nhap_thuc_nhan_gia_su.sql' $roadmapSqlRef
    Invoke-SqlFile 'database/09_fn_danh_gia_tien_do_lo_trinh.sql' $roadmapSqlRef
    Test-Sql 'Tích hợp SQL thật Minh/Trí: thu nhập và tiến độ khớp đối chứng Vinh' @'
IF dbo.fn_TinhThuNhapThucNhanGiaSu('ND002','2026-11-09T17:00:00','2026-11-10T17:00:00')<>2720000
 OR dbo.fn_DanhGiaTienDoLoTrinh('LT009')<>N'Hoàn thành - 100.00%'
 THROW 51999,'SQL that khong khop doi chung Vinh',1;
'@
}

foreach($sourcePath in $localSourceHashes.Keys){
    if((Get-FileHash -LiteralPath (Join-Path $repoRoot $sourcePath) -Algorithm SHA256).Hash -ne $localSourceHashes[$sourcePath]){
        throw "Nguồn local thay đổi trong khi chạy: $sourcePath. Chạy lại trước khi dùng kết quả."
    }
}
# Hoàn tất cả cleanup bắt buộc trước khi công bố Passed.
Stop-SqlTestRuntime $runtimeLease
if ($runtimeEvidencePath) { $runtimeLease | ConvertTo-Json | Set-Content -LiteralPath $runtimeEvidencePath -Encoding UTF8 }
$evidence = [ordered]@{ Status='Passed'; Date=(Get-Date).ToString('o'); Server=$Server; Database=$databaseName; ReadCommittedSnapshot=[bool]$ReadCommittedSnapshot;
    ClockMode=$clockMode; AsOfUtc=$AsOfUtc; SeedSnapshotUtc=$seedSnapshotUtc;
    SeedLoadMode=$seedLoadMode; SeedClockUtc=$seedClockUtc;
    Scope=$integrationScope; LocalSourceHashes=$localSourceHashes; TestSuite=$TestSuite; FullSchema=[bool]$FullSchema; RuntimePowerEvidence=$runtimeEvidencePath;
    References=@{Accounts=$accountsSqlRef;Packages=$packageSqlRef;Materials=$materialsSqlRef;Curriculum=$(if($FullSchema){$curriculumSqlRef}else{''});Roadmaps=$(if($FullSchema){$roadmapSqlRef}else{''})};
    Passed=$script:results.Count; Failed=0; Tests=$script:results }
$evidence | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $evidenceDir 'sql-test-results.json') -Encoding UTF8
$evidence | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $modeEvidencePath -Encoding UTF8
Write-Host "All $($script:results.Count) tests passed. Database kept: $databaseName"
} catch {
    $failure=@{Status='Failed';Stage='Execution';Date=(Get-Date).ToString('o');Database=$databaseName;TestSuite=$TestSuite;PackageSqlRef=$packageSqlRef;Error=$_.Exception.Message;Tests=$script:results}
    foreach($path in @($commonEvidencePath,$modeEvidencePath)){$failure | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $path -Encoding UTF8}
    throw
} finally {
    if($null -ne $runtimeLease){
        Stop-SqlTestRuntime $runtimeLease
        if ($runtimeEvidencePath) { $runtimeLease | ConvertTo-Json | Set-Content -LiteralPath $runtimeEvidencePath -Encoding UTF8 }
    }
}
