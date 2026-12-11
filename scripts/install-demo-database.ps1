param(
    [Parameter(Mandatory)][string]$Database,
    [string]$Server = 'tcp:127.0.0.1,1433'
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
$connectionSettings = [System.Data.SqlClient.SqlConnectionStringBuilder]::new()
$connectionSettings['Data Source'] = $Server
$connectionSettings['Initial Catalog'] = $Database
$connectionSettings['Integrated Security'] = $true
$connectionSettings['Encrypt'] = $true
$connectionSettings['TrustServerCertificate'] = $true
$connection = [System.Data.SqlClient.SqlConnection]::new($connectionSettings.ConnectionString)

$connection.Open()
$transaction = $null
try {
    $transaction = $connection.BeginTransaction()
    $command = $connection.CreateCommand()
    $command.Transaction = $transaction
    $command.CommandTimeout = 120
    $command.CommandText = @'
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
IF DB_ID() <= 4 OR EXISTS (SELECT 1 FROM sys.tables WHERE is_ms_shipped = 0)
    THROW 51980, N'Chỉ cài schema vào database người dùng đang trống.', 1;
'@
    [void]$command.ExecuteNonQuery()

    function Install-SqlFiles([string[]]$Names, [switch]$Historical) {
        foreach ($name in $Names) {
            $source = Get-Content -LiteralPath (Join-Path $repoRoot ('database/' + $name)) -Raw -Encoding UTF8
            if ($Historical) {
                # Chỉ module dùng trong lúc nạp ảnh chụp seed đọc mốc 29/11.
                $source = $source.Replace('SYSUTCDATETIME()', "CONVERT(datetime2(7), '2026-11-29T03:00:00', 126)")
            }
            foreach ($batch in [regex]::Split($source, '(?im)^[ \t]*GO[ \t]*(?:--[^\r\n]*)?\r?$')) {
                if ([string]::IsNullOrWhiteSpace($batch)) { continue }
                $command.CommandText = $batch
                try {
                    [void]$command.ExecuteNonQuery()
                } catch {
                    throw "Lỗi khi cài ${name}: $($_.Exception.Message)"
                }
            }
        }
    }

    Install-SqlFiles @(
        'b01_b07_ddl_tai_khoan_va_ho_so.sql',
        'b15_ddl_lo_trinh.sql',
        'b16_b18_ddl_chu_de_tien_quyet_muc_hoc.sql',
        'b09_b11_ddl_goi_va_giao_dich.sql',
        '01_ddl_lich_hoc.sql',
        'b14_b19_b22_ddl_danh_gia_tai_lieu_bai_tap.sql',
        'b01_b07_du_lieu_mau_tai_khoan_va_ho_so.sql',
        '05_trg_cap_nhat_so_buoi_tieu_hao.sql',
        'b16_b18_trg_tien_quyet_va_ngon_ngu.sql'
    )
    $historicalModules = @(
        '04_trg_lich_hoc.sql',
        'b14_b19_b22_trg_danh_gia_tai_lieu_bai_tap.sql',
        '04d_trg_goi_va_sp_thanh_toan.sql'
    )
    Install-SqlFiles $historicalModules -Historical
    Install-SqlFiles @(
        'b09_b11_du_lieu_mau_goi_va_giao_dich.sql',
        'b15_du_lieu_mau_lo_trinh.sql',
        'b16_b18_du_lieu_mau_chu_de_tien_quyet_muc_hoc.sql',
        '02_du_lieu_mau_lich_hoc.sql',
        'b14_b19_b22_du_lieu_mau_danh_gia_tai_lieu_bai_tap.sql'
    )
    Install-SqlFiles $historicalModules
    Install-SqlFiles @(
        '03_sp_crud_goi_chao_ban.sql',
        '04b_trg_lich_hoc_khi_van_hanh.sql',
        '04a_sp_doi_lich.sql',
        '04c_sp_huy_buoi_hoc.sql',
        '06_sp_tim_kiem_goi_chao_ban.sql',
        '07_sp_thong_ke_doanh_thu_gia_su.sql',
        '08_fn_thu_nhap_thuc_nhan_gia_su.sql',
        '09_fn_danh_gia_tien_do_lo_trinh.sql',
        '12_sp_thao_tac_portal.sql'
    )

    $transaction.Commit()
    Write-Host "Đã cài schema và dữ liệu demo vào $Database."
} catch {
    if ($transaction -and $transaction.Connection) { $transaction.Rollback() }
    throw
} finally {
    $connection.Dispose()
}
