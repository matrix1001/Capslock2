param([Parameter(Mandatory=$true)][int]$Hwnd, [Parameter(Mandatory=$true)][string]$OutFile, [uint32]$Flags = 2, [switch]$Screen)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class WindowCapture {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdcBlt, uint nFlags);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
"@
[WindowCapture]::SetProcessDPIAware() | Out-Null
$r = New-Object WindowCapture+RECT
[WindowCapture]::GetWindowRect([IntPtr]$Hwnd, [ref]$r) | Out-Null
$w = [Math]::Max(1, $r.Right - $r.Left)
$h = [Math]::Max(1, $r.Bottom - $r.Top)
$bmp = New-Object System.Drawing.Bitmap($w, $h)
$g = [System.Drawing.Graphics]::FromImage($bmp)
if ($Screen) {
    $g.CopyFromScreen($r.Left, $r.Top, 0, 0, (New-Object System.Drawing.Size($w, $h)))
} else {
    $hdc = $g.GetHdc()
    [WindowCapture]::PrintWindow([IntPtr]$Hwnd, $hdc, $Flags) | Out-Null
    $g.ReleaseHdc($hdc)
}
$g.Dispose()
$bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
