# Các ca này chỉ kiểm cấu hình bị từ chối, không tạo DB hoặc gọi SQL.
$ErrorActionPreference='Stop'
$repoRoot=Split-Path $PSScriptRoot -Parent
$cases=@(
    @{Name='Thiếu commit';Script='run-sql-tests.ps1';Args=@{PackageSqlRef='missing-review-commit-0112';TestSuite='PaymentIntegration'};Result='sql-test-results.json'},
    @{Name='Commit thiếu module';Script='run-sql-tests.ps1';Args=@{PackageSqlRef='609b3fb';TestSuite='PaymentIntegration'};Result='sql-test-results.json'},
    @{Name='Sai bộ kiểm thử';Script='run-sql-tests.ps1';Args=@{PackageSqlRef='cd1db69';TestSuite='Scheduling'};Result='sql-test-results.json'},
    @{Name='Thiếu đồng hồ seed';Script='run-sql-tests.ps1';Args=@{SeedAtScenarioTime=$true};Result='sql-test-results.json'},
    @{Name='Ngày sai';Script='run-sql-tests.ps1';Args=@{AsOfUtc='bad-date'};Result='sql-test-results.json'},
    @{Name='Matrix thiếu commit';Script='run-sql-date-matrix.ps1';Args=@{PackageSqlRef='missing-review-commit-0112';TestSuite='PaymentIntegration'};Result='sql-date-matrix-payment.json'}
)
foreach($case in $cases){
    $rejected=$false
    $arguments=$case.Args
    try { & (Join-Path $PSScriptRoot $case.Script) @arguments 2>$null }
    catch {$rejected=$true}
    $result=Get-Content -LiteralPath (Join-Path $repoRoot ".local/$($case.Result)") -Raw | ConvertFrom-Json
    if(-not $rejected -or $result.Status -ne 'Failed' -or -not $result.Error){
        throw "$($case.Name) không ghi nhận thất bại đúng cách."
    }
    Write-Host "PASS $($case.Name): Failed evidence, không dùng Passed cũ"
}
# Kiểm biểu thức bảo vệ tên DB thật của script cấu hình, không chạy tạo login/.env.
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'scripts/configure-local-backend.ps1'),[ref]$tokens,[ref]$errors)
$guard=$ast.Find({param($node) $node -is [Management.Automation.Language.BinaryExpressionAst] -and $node.Operator -eq 'Inotmatch' -and $node.Left.Extent.Text -eq '$dbName'},$true)
if(-not $guard){throw 'Không tìm thấy guard tên DB của script cấu hình'}
$pattern=$guard.Right.SafeGetValue()
foreach($dbName in @('lingtutor_test_lich_hoc_20261201_122501_001_01','lingtutor_test_lich_hoc_20261201_123827_917_99')){
    if($dbName -notmatch $pattern){throw 'Script cấu hình từ chối tên DB hợp lệ'}
}
foreach($dbName in @('lingtutor','BK_LingTutor_Demo','master','BTL2_Nhom8','lingtutor_test_lich_hoc_20261201_123827_917_00','lingtutor_test_lich_hoc_20261201_123827_917_extra')){
    if($dbName -match $pattern){throw 'Script cấu hình nhận tên DB ngoài phạm vi'}
}
Write-Host 'PASS script cấu hình nhận tên DB kiểm thử và chặn tên ngoài phạm vi'
