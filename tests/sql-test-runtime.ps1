# Công cụ chạy test trên Windows, không ghép vào SQL sản phẩm.
# Chỉ chặn idle sleep trong lượt đang chạy. Không đổi power plan/màn hình.
if(-not ('SqlTestPower' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class SqlTestPower {
    public const uint Continuous = 0x80000000;
    public const uint SystemRequired = 0x00000001;
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern uint SetThreadExecutionState(uint flags);
    [DllImport("kernel32.dll")]
    public static extern uint GetCurrentThreadId();
}
'@
}
function Start-SqlTestRuntime {
    $state=[SqlTestPower]::SetThreadExecutionState([SqlTestPower]::Continuous -bor [SqlTestPower]::SystemRequired)
    if($state -eq 0){throw "Không tạo được yêu cầu giữ hệ thống hoạt động: $([Runtime.InteropServices.Marshal]::GetLastWin32Error())"}
    return [pscustomobject]@{
        ThreadId=[SqlTestPower]::GetCurrentThreadId(); PreviousState=$state
        StartedUtc=[DateTime]::UtcNow.ToString('o'); Released=$false; ReleasedUtc=$null
        Policy='ES_CONTINUOUS|ES_SYSTEM_REQUIRED only; restore previous thread state in finally'
    }
}
function Stop-SqlTestRuntime($Lease) {
    if($Lease.Released){return}
    if($Lease.ThreadId -ne [SqlTestPower]::GetCurrentThreadId()){throw 'Phải giải phóng power request trên cùng OS thread'}
    $result=[SqlTestPower]::SetThreadExecutionState($Lease.PreviousState -bor [SqlTestPower]::Continuous)
    if($result -eq 0){throw 'Không khôi phục được power request sau test'}
    $Lease.Released=$true
    $Lease.ReleasedUtc=[DateTime]::UtcNow.ToString('o')
}
function Get-SqlTestThreadPowerState {
    # API trả trạng thái trước đó. Đọc rồi khôi phục ngay trên cùng thread.
    $state=[SqlTestPower]::SetThreadExecutionState([SqlTestPower]::Continuous -bor [SqlTestPower]::SystemRequired)
    if($state -eq 0){throw 'Không đọc được power request hiện hành'}
    if([SqlTestPower]::SetThreadExecutionState($state -bor [SqlTestPower]::Continuous) -eq 0){throw 'Không khôi phục được trạng thái sau khi đọc'}
    return $state
}
