param([string]$Schematic, [string]$OutPng, [int]$WaitSec = 15)
# Opens the schematic in the PSIM GUI, maximizes the window, saves a screenshot
# of it and closes PSIM again.
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win {
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
  public struct RECT { public int Left, Top, Right, Bottom; }
}
"@
$p = Start-Process -FilePath "E:\Altair\Altair_PSIM_2026\PSIM.exe" -ArgumentList "`"$Schematic`"" -PassThru
$h = [IntPtr]::Zero
$leaf = [System.IO.Path]::GetFileName($Schematic)
for ($i = 0; $i -lt 120; $i++) {               # wait until the schematic is loaded (up to 60 s)
    Start-Sleep -Milliseconds 500
    $p.Refresh()
    if ($p.MainWindowHandle -ne [IntPtr]::Zero -and $p.MainWindowTitle -like "*$leaf*") {
        $h = $p.MainWindowHandle; break
    }
}
Start-Sleep -Seconds 3
if ($h -eq [IntPtr]::Zero) { Stop-Process -Id $p.Id -Force; throw "PSIM window not found" }
[Win]::ShowWindow($h, 3) | Out-Null          # maximize
[Win]::SetForegroundWindow($h) | Out-Null
Start-Sleep -Seconds 3
$r = New-Object Win+RECT
[Win]::GetWindowRect($h, [ref]$r) | Out-Null
$w = $r.Right - $r.Left; $hgt = $r.Bottom - $r.Top
$bmp = New-Object System.Drawing.Bitmap $w, $hgt
$g = [System.Drawing.Graphics]::FromImage($bmp)
$hdc = $g.GetHdc()
[Win]::PrintWindow($h, $hdc, 2) | Out-Null   # PW_RENDERFULLCONTENT
$g.ReleaseHdc($hdc)
$bmp.Save($OutPng, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
"title: $($p.MainWindowTitle)  size: $w x $hgt"
Stop-Process -Id $p.Id -Force
