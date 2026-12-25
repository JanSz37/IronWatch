# Captures the simulator window n times, every ms milliseconds, into one picture. Used by screens.sh.
param([int]$n,[int]$ms,$out)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public struct R { public int L,T,Rt,B; }
public class W {
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
 [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);
 [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
 [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
}
"@
$h=(Get-Process simulator).MainWindowHandle; $was=[W]::IsIconic($h); if($was){[void][W]::ShowWindow($h,4); Start-Sleep 1}
$r=New-Object R; [void][W]::GetWindowRect($h,[ref]$r)
$s=New-Object Drawing.Bitmap 1200,(300*[math]::Ceiling($n/4)); $sg=[Drawing.Graphics]::FromImage($s)
for($i=0;$i -lt $n;$i++){ $b=New-Object Drawing.Bitmap ($r.Rt-$r.L),($r.B-$r.T); $g=[Drawing.Graphics]::FromImage($b); $dc=$g.GetHdc(); [void][W]::PrintWindow($h,$dc,2); $g.ReleaseHdc($dc)
 $sg.DrawImage($b,(New-Object Drawing.Rectangle (300*($i%4)),(300*[math]::Floor($i/4)),300,300),(New-Object Drawing.Rectangle 97,190,300,300),[Drawing.GraphicsUnit]::Pixel); $b.Dispose(); Start-Sleep -Milliseconds $ms }
$s.Save($out); if($was){[void][W]::ShowWindow($h,7)}; "window $($r.Rt-$r.L)x$($r.B-$r.T)"
