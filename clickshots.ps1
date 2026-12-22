<#
.SYNOPSIS
  Takes a screenshot on every mouse click, for building step-by-step guides and tech tips.

.DESCRIPTION
  Start it from PowerShell in the folder where the screenshots should go:

      powershell -ExecutionPolicy Bypass -File .\clickshots.ps1 -Name email-signature

  A folder <Name>_<date>_<time> is created in the current folder. Each mouse
  press saves one PNG taken BEFORE the click reaches the application, so the
  picture shows the button that is about to be pressed. The control under the
  cursor is read through Windows UI Automation and outlined in the picture (a ring marks the
  click point when no control is found);
  its name goes into the file name and into steps.md.

      003_143212_click_Save-button_Signatures-and-Stationery.png
      raw\003_143212_click_Save-button_Signatures-and-Stationery.png   (no markings)
      steps.md                                                (tutorial outline)

  Hotkeys while it runs:
      Ctrl+Shift+F9    screenshot now, without a click (progress or final screen)
      Ctrl+Shift+F10   pause / resume
      Ctrl+Shift+F12   stop  (Ctrl+C in this window also stops)

  Clicks on the terminal window that started the script are not recorded.

.PARAMETER Name
  Prefix of the output folder. Default: clickshots
.PARAMETER Scope
  Monitor = the monitor that was clicked (default), Window = only the clicked
  window, All = every monitor in one picture.
.PARAMETER OutRoot
  Where the output folder is created. Default: the current folder.
.PARAMETER NoHighlight
  Do not draw the outline and click marker (the main picture equals the raw one).
.PARAMETER NoRaw
  Do not keep the unmarked copies in raw\.
.PARAMETER Open
  Open the output folder in Explorer when recording stops.
#>
param(
    [string]$Name = 'clickshots',
    [ValidateSet('Monitor', 'Window', 'All')][string]$Scope = 'Monitor',
    [string]$OutRoot,
    [switch]$NoHighlight,
    [switch]$NoRaw,
    [switch]$Open
)

$ErrorActionPreference = 'Stop'

# The embedded C# is compiled by Windows PowerShell 5.1 (built into Windows).
# When started from PowerShell 7, hand over to 5.1.
if ($PSVersionTable.PSEdition -eq 'Core') {
    $fwd = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath, '-Name', $Name, '-Scope', $Scope)
    if ($OutRoot) { $fwd += @('-OutRoot', $OutRoot) }
    if ($NoHighlight) { $fwd += '-NoHighlight' }
    if ($NoRaw) { $fwd += '-NoRaw' }
    if ($Open) { $fwd += '-Open' }
    & "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" @fwd
    exit $LASTEXITCODE
}

if (-not $OutRoot) {
    $OutRoot = (Get-Location).ProviderPath
    # An elevated PowerShell starts in System32; do not write there.
    if ($OutRoot.StartsWith($env:windir, [StringComparison]::OrdinalIgnoreCase)) {
        $OutRoot = [Environment]::GetFolderPath('Desktop')
    }
}
$outDir = Join-Path $OutRoot ('{0}_{1:yyyy-MM-dd_HHmmss}' -f $Name, (Get-Date))
New-Item -ItemType Directory -Path $outDir -Force | Out-Null
if (-not $NoRaw) { New-Item -ItemType Directory -Path (Join-Path $outDir 'raw') -Force | Out-Null }
Set-Content -Path (Join-Path $outDir 'steps.md') -Encoding UTF8 -Value @(
    "# $Name"
    ''
    ('Recorded {0:yyyy-MM-dd HH:mm} on {1}.' -f (Get-Date), $env:COMPUTERNAME)
    ''
)

$source = @'
using System;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Automation;
using System.Windows.Forms;

namespace ClickShots
{
    internal sealed class ElementInfo
    {
        public string Name = "";
        public string Kind = "";
        public Rectangle Rect;
        public Point At;
        public long Tick;
    }

    internal sealed class Shot
    {
        public Bitmap Image;
        public Rectangle Area;
        public Rectangle WindowRect;
        public string Title;
        public Point At;
        public string Action;
        public DateTime Time;
        public long Tick;
        public ElementInfo Hover;
        public bool Asked;
    }

    public static class Recorder
    {
        [StructLayout(LayoutKind.Sequential)]
        private struct POINT { public int x; public int y; }
        [StructLayout(LayoutKind.Sequential)]
        private struct RECT { public int left; public int top; public int right; public int bottom; }
        [StructLayout(LayoutKind.Sequential)]
        private struct MSLLHOOKSTRUCT { public POINT pt; public uint mouseData; public uint flags; public uint time; public IntPtr extra; }
        [StructLayout(LayoutKind.Sequential)]
        private struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam; public IntPtr lParam; public uint time; public POINT pt; }

        private delegate IntPtr HookProc(int code, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll", SetLastError = true)]
        private static extern IntPtr SetWindowsHookEx(int id, HookProc proc, IntPtr hMod, uint threadId);
        [DllImport("user32.dll")]
        private static extern bool UnhookWindowsHookEx(IntPtr h);
        [DllImport("user32.dll")]
        private static extern IntPtr CallNextHookEx(IntPtr h, int code, IntPtr w, IntPtr l);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr GetModuleHandle(string name);
        [DllImport("kernel32.dll")]
        private static extern uint GetCurrentThreadId();
        [DllImport("kernel32.dll")]
        private static extern IntPtr GetConsoleWindow();
        [DllImport("user32.dll")]
        private static extern int GetMessage(out MSG m, IntPtr hwnd, uint min, uint max);
        [DllImport("user32.dll")]
        private static extern bool PostThreadMessage(uint id, uint msg, IntPtr w, IntPtr l);
        [DllImport("user32.dll")]
        private static extern bool RegisterHotKey(IntPtr hwnd, int id, uint mods, uint vk);
        [DllImport("user32.dll")]
        private static extern bool UnregisterHotKey(IntPtr hwnd, int id);
        [DllImport("user32.dll")]
        private static extern IntPtr WindowFromPoint(POINT p);
        [DllImport("user32.dll")]
        private static extern IntPtr GetAncestor(IntPtr hwnd, uint flags);
        [DllImport("user32.dll")]
        private static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")]
        private static extern bool GetCursorPos(out POINT p);
        [DllImport("user32.dll")]
        private static extern bool GetWindowRect(IntPtr hwnd, out RECT r);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern int GetWindowText(IntPtr hwnd, StringBuilder sb, int max);
        [DllImport("dwmapi.dll")]
        private static extern int DwmGetWindowAttribute(IntPtr hwnd, int attr, out RECT r, int size);
        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();
        [DllImport("user32.dll")]
        private static extern bool SetProcessDpiAwarenessContext(IntPtr ctx);

        public static readonly ConcurrentQueue<string> Messages = new ConcurrentQueue<string>();

        private static readonly HookProc proc = MouseProc;   // keeps the delegate alive
        private static readonly Stopwatch clock = Stopwatch.StartNew();
        private static BlockingCollection<Shot> queue;
        private static Thread hookThread, workThread, hoverThread;
        private static uint hookThreadId;
        private static IntPtr hook = IntPtr.Zero;
        private static IntPtr ignoreA = IntPtr.Zero, ignoreB = IntPtr.Zero;
        private static volatile bool running, paused;
        private static volatile ElementInfo hover;
        private static readonly AutoResetEvent ask = new AutoResetEvent(false);
        private static readonly ManualResetEvent answered = new ManualResetEvent(false);
        private static volatile bool asking;
        private static Point askAt;
        private static string outDir, scope;
        private static bool keepRaw, highlight;
        private static int seq;
        private static long lastTick = -10000;
        private static Point lastAt;
        private static string lastAction = "";

        public static bool Running { get { return running; } }
        public static int Count { get { return seq; } }

        public static void Start(string folder, string captureScope, bool raw, bool mark)
        {
            if (running) return;
            try { if (!SetProcessDpiAwarenessContext(new IntPtr(-4))) SetProcessDPIAware(); }
            catch (Exception) { try { SetProcessDPIAware(); } catch (Exception) { } }

            outDir = folder; scope = captureScope; keepRaw = raw; highlight = mark;
            seq = 0; paused = false; hover = null;
            ignoreA = GetForegroundWindow();
            ignoreB = GetConsoleWindow();
            queue = new BlockingCollection<Shot>();
            running = true;

            ManualResetEvent ready = new ManualResetEvent(false);
            hookThread = new Thread(delegate() { HookLoop(ready); });
            hookThread.IsBackground = true;
            hookThread.Start();
            ready.WaitOne(5000);

            workThread = new Thread(WorkLoop);
            workThread.IsBackground = true;
            workThread.Start();

            hoverThread = new Thread(HoverLoop);
            hoverThread.IsBackground = true;
            hoverThread.Start();
        }

        public static void Stop()
        {
            running = false;
            if (hookThread != null && hookThread.IsAlive)
            {
                PostThreadMessage(hookThreadId, 0x0012, IntPtr.Zero, IntPtr.Zero);   // WM_QUIT
                hookThread.Join(3000);
            }
            if (queue != null && !queue.IsAddingCompleted) queue.CompleteAdding();
            if (workThread != null) workThread.Join(15000);
        }

        private static void Log(string s) { Messages.Enqueue(s); }

        // ---------- hook thread: must stay fast, Windows drops slow hooks ----------

        private static void HookLoop(ManualResetEvent ready)
        {
            hookThreadId = GetCurrentThreadId();
            hook = SetWindowsHookEx(14, proc, GetModuleHandle(null), 0);   // WH_MOUSE_LL
            if (hook == IntPtr.Zero)
            {
                Log("! Could not install the mouse hook (error " + Marshal.GetLastWin32Error() + ").");
                running = false;
                ready.Set();
                return;
            }
            const uint mods = 0x0002 | 0x0004 | 0x4000;   // Ctrl + Shift, no repeat
            if (!RegisterHotKey(IntPtr.Zero, 1, mods, 0x78)) Log("! Ctrl+Shift+F9 is taken by another program.");
            if (!RegisterHotKey(IntPtr.Zero, 2, mods, 0x79)) Log("! Ctrl+Shift+F10 is taken by another program.");
            if (!RegisterHotKey(IntPtr.Zero, 3, mods, 0x7B)) Log("! Ctrl+Shift+F12 is taken by another program.");
            ready.Set();

            MSG m;
            while (GetMessage(out m, IntPtr.Zero, 0, 0) > 0)
            {
                if (m.message != 0x0312) continue;   // WM_HOTKEY
                int id = m.wParam.ToInt32();
                if (id == 1) { try { ManualShot(); } catch (Exception ex) { Log("! " + ex.Message); } }
                else if (id == 2) { paused = !paused; Log(paused ? "-- paused --" : "-- recording --"); }
                else if (id == 3) { running = false; break; }
            }
            UnhookWindowsHookEx(hook);
            hook = IntPtr.Zero;
            UnregisterHotKey(IntPtr.Zero, 1);
            UnregisterHotKey(IntPtr.Zero, 2);
            UnregisterHotKey(IntPtr.Zero, 3);
        }

        private static IntPtr MouseProc(int code, IntPtr wParam, IntPtr lParam)
        {
            if (code >= 0 && running && !paused)
            {
                int msg = wParam.ToInt32();
                string action = msg == 0x0201 ? "click" : msg == 0x0204 ? "right-click" : msg == 0x0207 ? "middle-click" : null;
                if (action != null)
                {
                    try
                    {
                        MSLLHOOKSTRUCT d = (MSLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(MSLLHOOKSTRUCT));
                        OnDown(action, new Point(d.pt.x, d.pt.y));
                    }
                    catch (Exception ex) { Log("! " + ex.Message); }
                }
            }
            return CallNextHookEx(IntPtr.Zero, code, wParam, lParam);
        }

        private static void OnDown(string action, Point at)
        {
            POINT p; p.x = at.X; p.y = at.Y;
            IntPtr root = GetAncestor(WindowFromPoint(p), 2);    // GA_ROOT
            if (root != IntPtr.Zero && (root == ignoreA || root == ignoreB)) return;

            long now = clock.ElapsedMilliseconds;
            bool repeat = action == lastAction && now - lastTick < 450
                          && Math.Abs(at.X - lastAt.X) < 5 && Math.Abs(at.Y - lastAt.Y) < 5;
            lastTick = now; lastAt = at; lastAction = action;
            if (repeat) return;                                   // second half of a double-click
            if (queue.Count >= 6) { Log("! Clicks are faster than saving; one was skipped."); return; }

            // If the cursor has not rested here, have the hover thread read the control now.
            // The click is not delivered to the application until this hook returns, so the
            // read still sees the screen as it was; the wait is short to stay inside the
            // time Windows allows a hook.
            bool settled = Settled(hover, at, now);
            if (!settled) { askAt = at; answered.Reset(); asking = true; ask.Set(); }

            Shot s = new Shot();
            s.Action = action; s.At = at; s.Tick = now; s.Time = DateTime.Now;
            FillWindow(s, root);
            s.Area = scope == "Monitor" ? Screen.FromPoint(at).Bounds : SystemInformation.VirtualScreen;
            s.Image = Grab(s.Area);
            if (!settled) answered.WaitOne(100);
            s.Hover = hover; s.Asked = !settled;
            queue.Add(s);
        }

        private static bool Settled(ElementInfo c, Point at, long now)
        {
            return c != null && !c.Rect.IsEmpty && c.Rect.Contains(at) && now - c.Tick < 5000
                   && Math.Abs(c.At.X - at.X) < 7 && Math.Abs(c.At.Y - at.Y) < 7;
        }

        private static void ManualShot()
        {
            if (!running || queue.Count >= 6) return;
            IntPtr fg = GetForegroundWindow();
            POINT p; GetCursorPos(out p);
            Shot s = new Shot();
            s.Action = "view"; s.At = new Point(p.x, p.y); s.Tick = clock.ElapsedMilliseconds; s.Time = DateTime.Now;
            FillWindow(s, fg);
            s.Area = scope != "Monitor" ? SystemInformation.VirtualScreen
                   : fg != IntPtr.Zero ? Screen.FromHandle(fg).Bounds : Screen.FromPoint(s.At).Bounds;
            s.Image = Grab(s.Area);
            queue.Add(s);
        }

        private static void FillWindow(Shot s, IntPtr root)
        {
            s.Title = ""; s.WindowRect = Rectangle.Empty;
            if (root == IntPtr.Zero) return;
            IntPtr owner = GetAncestor(root, 3);                  // GA_ROOTOWNER: menus and popups belong to it
            s.Title = TitleOf(root);
            s.WindowRect = RectOf(root);
            if (owner != IntPtr.Zero && owner != root)
            {
                if (s.Title.Length == 0) s.Title = TitleOf(owner);
                Rectangle o = RectOf(owner);
                if (!o.IsEmpty) s.WindowRect = s.WindowRect.IsEmpty ? o : Rectangle.Union(s.WindowRect, o);
            }
        }

        private static string TitleOf(IntPtr hwnd)
        {
            StringBuilder sb = new StringBuilder(256);
            GetWindowText(hwnd, sb, sb.Capacity);
            return sb.ToString().Trim();
        }

        private static Rectangle RectOf(IntPtr hwnd)
        {
            RECT r;
            bool ok = false;
            try { ok = DwmGetWindowAttribute(hwnd, 9, out r, 16) == 0; }   // visible frame, without the shadow
            catch (Exception) { r = new RECT(); }
            if (!ok && !GetWindowRect(hwnd, out r)) return Rectangle.Empty;
            if (r.right <= r.left || r.bottom <= r.top) return Rectangle.Empty;
            return Rectangle.FromLTRB(r.left, r.top, r.right, r.bottom);
        }

        private static Bitmap Grab(Rectangle area)
        {
            Bitmap bmp = new Bitmap(area.Width, area.Height, PixelFormat.Format24bppRgb);
            using (Graphics g = Graphics.FromImage(bmp))
                g.CopyFromScreen(area.Location, Point.Empty, area.Size, CopyPixelOperation.SourceCopy);
            return bmp;
        }

        // ---------- hover thread: remembers the control under the cursor ----------
        // The control is read while the cursor rests on it, because after the click
        // an installer page may already have changed.

        private static void HoverLoop()
        {
            while (running)
            {
                if (ask.WaitOne(60))
                {
                    hover = Query(askAt);
                    asking = false;
                    answered.Set();
                    continue;
                }
                if (paused) continue;
                POINT p;
                if (!GetCursorPos(out p)) continue;
                Point at = new Point(p.x, p.y);
                ElementInfo c = hover;
                if (c != null && c.At == at && clock.ElapsedMilliseconds - c.Tick < 1500) continue;
                hover = Query(at);
            }
        }

        private static ElementInfo Query(Point at)
        {
            try
            {
                long tick = clock.ElapsedMilliseconds;
                AutomationElement e = AutomationElement.FromPoint(new System.Windows.Point(at.X, at.Y));
                if (e == null) return null;
                ElementInfo i = Read(e);
                if (i == null) return null;
                // A label or icon inside a button: report the button.
                if (i.Kind == "Text" || i.Kind == "Image")
                {
                    AutomationElement parent = TreeWalker.ControlViewWalker.GetParent(e);
                    ElementInfo pi = parent == null ? null : Read(parent);
                    if (pi != null && (pi.Kind == "Button" || pi.Kind == "Hyperlink" || pi.Kind == "MenuItem"
                        || pi.Kind == "CheckBox" || pi.Kind == "RadioButton" || pi.Kind == "TabItem"
                        || pi.Kind == "ListItem" || pi.Kind == "SplitButton"))
                    {
                        if (pi.Name.Length == 0) pi.Name = i.Name;
                        i = pi;
                    }
                }
                i.At = at; i.Tick = tick;
                return i;
            }
            catch (Exception) { return null; }
        }

        private static ElementInfo Read(AutomationElement e)
        {
            try
            {
                AutomationElement.AutomationElementInformation cur = e.Current;
                ElementInfo i = new ElementInfo();
                i.Name = (cur.Name ?? "").Trim();
                ControlType ct = cur.ControlType;
                i.Kind = ct == null ? "" : ct.ProgrammaticName.Replace("ControlType.", "");
                System.Windows.Rect r = cur.BoundingRectangle;
                if (r.IsEmpty || double.IsInfinity(r.Width) || double.IsInfinity(r.Height) || double.IsNaN(r.X))
                    i.Rect = Rectangle.Empty;
                else
                    i.Rect = new Rectangle((int)r.X, (int)r.Y, (int)r.Width, (int)r.Height);
                return i;
            }
            catch (Exception) { return null; }
        }

        // ---------- worker thread: names, marks and saves ----------

        private static void WorkLoop()
        {
            foreach (Shot s in queue.GetConsumingEnumerable())
            {
                try { Save(s); }
                catch (Exception ex) { Log("! Could not save a screenshot: " + ex.Message); }
                finally { s.Image.Dispose(); }
            }
        }

        private static ElementInfo Resolve(Shot s)
        {
            ElementInfo c = s.Hover;
            if (Settled(c, s.At, s.Tick + 1000)) return c;
            if (s.Asked)
            {
                // The read for this point began before the click was delivered; let it finish.
                for (int i = 0; i < 20 && asking; i++) Thread.Sleep(50);
                ElementInfo h = hover;
                if (h != null && h.At == s.At && !h.Rect.IsEmpty && h.Rect.Contains(s.At)) return h;
            }
            bool cOk = c != null && !c.Rect.IsEmpty && c.Rect.Contains(s.At) && s.Tick - c.Tick < 5000;
            ElementInfo live = Query(s.At);
            bool lOk = live != null && !live.Rect.IsEmpty && live.Rect.Contains(s.At);
            if (cOk && lOk) return Area(live.Rect) < Area(c.Rect) ? live : c;
            return cOk ? c : (lOk ? live : null);
        }

        private static long Area(Rectangle r) { return (long)r.Width * r.Height; }

        private static void Save(Shot s)
        {
            Rectangle crop = s.Area;
            if (scope == "Window" && !s.WindowRect.IsEmpty)
            {
                Rectangle w = Rectangle.Intersect(s.WindowRect, s.Area);
                if (w.Width > 60 && w.Height > 60) crop = w;
            }

            ElementInfo el = s.Action == "view" ? null : Resolve(s);
            bool specific = false;
            if (el != null)
            {
                Rectangle reference = s.WindowRect.IsEmpty ? crop : s.WindowRect;
                specific = !el.Rect.IsEmpty && Area(el.Rect) * 2 < Area(reference);
                if (!specific && (el.Kind == "Pane" || el.Kind == "Window" || el.Kind == "Document"
                                  || el.Kind == "Group" || el.Kind == "Custom" || el.Kind == ""))
                    el = null;                                    // only the window background was found
            }

            int n = Interlocked.Increment(ref seq);
            string name = n.ToString("000") + "_" + s.Time.ToString("HHmmss") + "_" + s.Action;
            if (el != null)
            {
                string part = Slug(el.Name, 40);
                string kind = el.Kind.ToLowerInvariant();
                if (part.Length > 0 && kind.Length > 0) part += "-" + kind; else part += kind;
                if (part.Length > 0) name += "_" + part;
            }
            string win = Slug(s.Title, 30);
            if (win.Length > 0) name += "_" + win;
            string file = name + ".png";

            Rectangle local = new Rectangle(crop.X - s.Area.X, crop.Y - s.Area.Y, crop.Width, crop.Height);
            using (Bitmap pic = s.Image.Clone(local, PixelFormat.Format24bppRgb))
            {
                if (keepRaw) pic.Save(Path.Combine(Path.Combine(outDir, "raw"), file), ImageFormat.Png);
                if (highlight && s.Action != "view")
                {
                    using (Graphics g = Graphics.FromImage(pic))
                    {
                        g.SmoothingMode = SmoothingMode.AntiAlias;
                        float k = Math.Max(1f, s.Area.Height / 1080f);
                        Color col = Color.FromArgb(255, 45, 85);
                        if (specific)
                        {
                            Rectangle r = el.Rect;
                            r.Offset(-crop.X, -crop.Y);
                            r.Inflate((int)(4 * k), (int)(4 * k));
                            using (Pen pen = new Pen(col, 3f * k)) g.DrawRectangle(pen, r);
                        }
                        else
                        {
                            // No control found: mark the click point instead.
                            float rad = 13f * k, cx = s.At.X - crop.X, cy = s.At.Y - crop.Y;
                            using (SolidBrush b = new SolidBrush(Color.FromArgb(70, col)))
                                g.FillEllipse(b, cx - rad, cy - rad, rad * 2, rad * 2);
                            using (Pen pen = new Pen(col, 2f * k))
                                g.DrawEllipse(pen, cx - rad, cy - rad, rad * 2, rad * 2);
                        }
                    }
                }
                pic.Save(Path.Combine(outDir, file), ImageFormat.Png);
            }

            string what;
            if (s.Action == "view") what = "Screen";
            else
            {
                what = s.Action == "click" ? "Click" : s.Action == "right-click" ? "Right-click" : "Middle-click";
                if (el != null)
                {
                    string label = el.Name.Length > 60 ? el.Name.Substring(0, 60) + "..." : el.Name;
                    label = label.Replace("\r", " ").Replace("\n", " ");
                    if (label.Length > 0) what += " \"" + label + "\"";
                    if (el.Kind.Length > 0) what += " (" + el.Kind.ToLowerInvariant() + ")";
                }
            }
            string place = s.Title.Length > 0 ? (s.Action == "view" ? ": " : " in ") + "\"" + s.Title + "\"" : "";

            string md = "## Step " + n + " - " + what + place + "\r\n\r\n![Step " + n + "](" + file + ")\r\n\r\n";
            File.AppendAllText(Path.Combine(outDir, "steps.md"), md, new UTF8Encoding(false));
            Log("[" + n.ToString("000") + "] " + what + place + "  ->  " + file);
        }

        private static string Slug(string text, int max)
        {
            if (string.IsNullOrEmpty(text)) return "";
            StringBuilder sb = new StringBuilder();
            bool dash = false;
            foreach (char ch in text)
            {
                if (ch == '&' || ch == '\'') continue;            // accelerator marks, apostrophes
                if (char.IsLetterOrDigit(ch)) { sb.Append(ch); dash = false; }
                else if (!dash && sb.Length > 0) { sb.Append('-'); dash = true; }
                if (sb.Length >= max) break;
            }
            return sb.ToString().Trim('-');
        }
    }
}
'@

$refs = 'System.Drawing', 'System.Windows.Forms', 'UIAutomationClient', 'UIAutomationTypes', 'WindowsBase' | ForEach-Object {
    [Reflection.Assembly]::LoadWithPartialName($_).Location
}
Add-Type -TypeDefinition $source -ReferencedAssemblies $refs -IgnoreWarnings -WarningAction SilentlyContinue

function Show-Messages {
    $line = $null
    while ([ClickShots.Recorder]::Messages.TryDequeue([ref]$line)) {
        if ($line.StartsWith('!')) { Write-Host $line -ForegroundColor Yellow } else { Write-Host $line }
    }
}

[ClickShots.Recorder]::Start($outDir, $Scope, (-not $NoRaw), (-not $NoHighlight))

Write-Host ''
Write-Host "Recording clicks to $outDir" -ForegroundColor Green
Write-Host '  Ctrl+Shift+F9   screenshot now (no click)'
Write-Host '  Ctrl+Shift+F10  pause / resume'
Write-Host '  Ctrl+Shift+F12  stop   (or Ctrl+C here)'
Write-Host ''

try {
    while ([ClickShots.Recorder]::Running) {
        Show-Messages
        Start-Sleep -Milliseconds 150
    }
}
finally {
    [ClickShots.Recorder]::Stop()
    Show-Messages
    Write-Host ''
    Write-Host ("{0} screenshots saved in {1}" -f [ClickShots.Recorder]::Count, $outDir) -ForegroundColor Green
    if ($Open) { Invoke-Item $outDir }
}
