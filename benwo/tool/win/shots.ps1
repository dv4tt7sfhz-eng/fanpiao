# 在 GitHub 的 Windows 桌面上：装好、打开、看主页，再打开一个标题像 B 站的网页，看换路页会不会整屏出来
$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force shots-win | Out-Null
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices; using System.Text;
public class U {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  public struct R { public int l, t, r, b; }
}
"@
[U]::SetProcessDPIAware() | Out-Null
try { Set-DisplayResolution -Width 1920 -Height 1080 -Force } catch { "改不了分辨率" }
Start-Sleep 2
function Front { $s = New-Object Text.StringBuilder 300; $h = [U]::GetForegroundWindow(); [U]::GetWindowTextW($h, $s, 300) | Out-Null; $r = New-Object U+R; [U]::GetWindowRect($h, [ref]$r) | Out-Null; "$($s.ToString()) [$($r.l),$($r.t) $($r.r - $r.l)x$($r.b - $r.t)]" }
function Shot($n) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; $g = [Drawing.Graphics]::FromImage($m); $g.CopyFromScreen(0, 0, 0, 0, $m.Size)
  $e = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'; $p = New-Object Drawing.Imaging.EncoderParameters 1; $p.Param[0] = New-Object Drawing.Imaging.EncoderParameter ([Drawing.Imaging.Encoder]::Quality), 90L
  $m.Save("$PWD/shots-win/$n.jpg", $e, $p); "$n  最前面：$(Front)"
}
function Click($x, $y) { [U]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -Milliseconds 300; [U]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); [U]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero) }
function Key($k) { [System.Windows.Forms.SendKeys]::SendWait($k) }

# 1. 真的装一遍
$setup = Get-ChildItem ../out-win/*.exe | Select-Object -First 1
$w = Start-Process $setup.FullName -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES' -PassThru -Wait
"安装返回：$($w.ExitCode)"
$exe = "$env:LOCALAPPDATA\Programs\Benwo\benwo.exe"
Test-Path $exe
# 2. 第一次打开
Start-Process $exe
Start-Sleep 14; Shot '01-first'
$p = Get-Process benwo -ErrorAction SilentlyContinue; "在跑：$($p.Count)，内存 $([int]($p.WorkingSet64 / 1MB)) MB"
taskkill /IM benwo.exe /F | Out-Null
Start-Sleep 1
# 3. 演示状态：设置已走完、三条路都在「建立」
Start-Process $exe -ArgumentList '--demo'
Start-Sleep 25; Shot '02-now'
# 换一个分页，再点光球打一句话
Key '{RIGHT}'; for ($i = 0; $i -lt 4; $i++) { Start-Sleep -Milliseconds 300; Shot ("02-tab-{0:d2}" -f $i) }; Key '{RIGHT}'; Start-Sleep 3; Shot '02-tab2'
Key '{ENTER}'; Start-Sleep 3; Shot '02-talk'; Key 'hello'; Start-Sleep 1; Shot '02-type'; Key '{ENTER}'; for ($i = 0; $i -lt 4; $i++) { Start-Sleep -Milliseconds 700; Shot ("02-answer-{0:d2}" -f $i) }
Key '{ESC}'; Start-Sleep 2; Shot '02-back'
Start-Process $exe; Start-Sleep 3; "再点一次图标，还是 $((Get-Process benwo).Count) 个"
# 4. 打开一个标题像 B 站的网页
'<!doctype html><meta charset=utf8><title>猫咪合集笑死我了_哔哩哔哩_bilibili</title><body style="background:#fff;font:40px sans-serif">假的 B 站页面</body>' | Set-Content -Encoding utf8 "$env:TEMP\b.html"
'<!doctype html><meta charset=utf8><title>【高数上】第3讲 极限的定义_哔哩哔哩_bilibili</title><body style="font:40px sans-serif">网课页面</body>' | Set-Content -Encoding utf8 "$env:TEMP\s.html"
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
Start-Process $edge -ArgumentList '--no-first-run --disable-features=msEdgeFirstRun --new-window', "file:///$env:TEMP/s.html".Replace('\', '/')
Start-Sleep 9; Shot '03-study-page'
Start-Process $edge -ArgumentList '--no-first-run --new-window', "file:///$env:TEMP/b.html".Replace('\', '/')
for ($i = 0; $i -lt 18; $i++) { Start-Sleep -Milliseconds 700; Shot ("04-gate-{0:d2}" -f $i) }
Start-Sleep 5; Shot '05-after-auto'
Start-Sleep 9; Shot '06-later'
Key '{ESC}'; Start-Sleep 3; Shot '07-esc'
# 5. 换路页开着时去了记事本：要让开，记事本留在最前面
Start-Process $edge -ArgumentList '--no-first-run --new-window', "file:///$env:TEMP/b.html".Replace('\', '/')
Start-Sleep 6; Shot '08-gate-again'
Start-Process notepad; Start-Sleep 4; Shot '09-notepad'
if ((Front) -match '本我') { "::warning::去了记事本，换路页没有让开" }
Get-ChildItem "$env:APPDATA\com.benwo" -Recurse -ErrorAction SilentlyContinue | ForEach-Object { "$($_.FullName) $($_.Length)" } | Tee-Object shots-win/files.txt
$l = Get-ChildItem "$env:APPDATA\com.benwo" -Recurse -Filter log.txt | Select-Object -First 1
if ($l) { Get-Content $l.FullName -Encoding utf8 | Tee-Object shots-win/log.txt | Select-Object -Last 80 }
Get-Process benwo -ErrorAction SilentlyContinue | ForEach-Object { "CPU 秒 $([int]$_.CPU)，内存 $([int]($_.WorkingSet64 / 1MB)) MB" }
Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Application Error' } -MaxEvents 3 -ErrorAction SilentlyContinue | Format-List TimeCreated, Message | Tee-Object shots-win/crash.txt
exit 0
