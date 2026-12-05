# 가사 오버레이 — 바탕이 완전히 투명한 가사 창 (이 프로그램의 유일한 오버레이)
# 플레이어가 지금 곡·가사 묶음을 이 창의 창구(http://127.0.0.1:47613)로 알려 주면 overlay\now_playing.json 에 써 두고
# 이 창이 읽어서 보여 줌. 브라우저 창이 아니라서 어느 브라우저를 써도 바탕 투명·클릭 통과가 됨.
#
# 실행: 한 번 켜 두면 뒤에서 계속 돌고(숨어 있을 때는 거의 일하지 않음), 화면의 '오버레이 켜기/끄기' 단추는 보이기·숨기기만 함
#       (설정 파일의 enabled — 어느 브라우저든, 서버가 없어도 바로). 켜 두는 방법:
#       · 서버를 켜면 서버가 뒤에서 띄움 (-Background: 보이기·숨기기는 지난 상태 그대로)
#       · 서버 없이 쓸 때는 lyrics_overlay.bat 을 한 번 더블클릭 (보이기로 바뀜 · 이미 켜져 있으면 보이기만 함)
#       켤 때마다 이 컴퓨터 사용자에 'musicoverlay:' 링크도 등록 (HKCU\Software\Classes\musicoverlay — 링크로 켜 주는 브라우저용)
#       완전히 끄기: 알림 영역 아이콘 → 종료 (또는 설정 파일의 quit_at)
# 설정: 플레이어·바깥 틀의 ⚙ → '가사 오버레이 설정' 창 (WEB\overlay\lyrics_overlay.json — 바꾸면 곧바로 반영)
#       붙일 프로그램(그 창이 앞에 있을 때만 보임) · 클릭 통과 · 곡 정보 줄 · 글자 크기 · 테두리 두께 · 불투명도 · 가로 폭 · 위치 처음으로
#       설정 창이 열려 있는 동안은 붙일 프로그램과 상관없이 보이고 끌어 옮길 수 있음 (닫으면 원래대로)
# 알림 영역 아이콘(우클릭): 클릭 통과 · 종료
# 발음·번역 줄은 플레이어의 '발음'·'번역' 체크를 그대로 따름. 플레이어가 15초 넘게 소식이 없으면(닫힘) 가사를 숨김
# 영상 오버레이 (2026-11-28): 플레이어의 PiP 창에 불투명도 · 클릭 통과 · 위 막대 없애기 — PiP 를 띄우면 켜짐 (2026-12-02, ⚙ › 영상 오버레이)
#       붙일 프로그램이 정해져 있으면 영상도 그 창이 앞에 있을 때만 보임 (2026-12-05)

param(
    [Parameter(Position = 0)][string]$Url = '',   # 'musicoverlay:start' 링크로 켰을 때 (bat 처럼 보이기)
    [switch]$Background,    # 서버가 뒤에서 띄울 때: 보이기·숨기기는 지난 상태 그대로, 이미 켜져 있으면 그냥 끝냄
    [int]$Test = 0,         # 시험: 화면 밖에 띄우고 이 초만큼 뒤에 그린 글자를 출력하고 끝냄
    [string]$NowFile = '',  # 시험: 플레이어 소식 파일을 다른 곳에서 (프로그램 목록도 그 폴더에 씀)
    [string]$CfgFile = ''   # 시험: 설정 파일을 다른 곳에서
)

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Collections.Generic; using System.Diagnostics; using System.Runtime.InteropServices; using System.Text;
// 영상 오버레이 (user request 2026-11-28): the browsers' PiP windows — see-through, click-through, the top bar cut off, moved
// by dragging the video. Window sizes in real pixels (this thread per-monitor aware while it looks), like the PiP page's
public class PipWin {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int idx);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int idx, int val);
    [DllImport("user32.dll")] static extern bool SetLayeredWindowAttributes(IntPtr h, uint key, byte alpha, uint flags);
    [DllImport("user32.dll")] static extern bool GetLayeredWindowAttributes(IntPtr h, out uint key, out byte alpha, out uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    public struct RECT { public int L, T, R, B; }
    public struct POINT { public int X, Y; }
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern int GetWindowRgnBox(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern int SetWindowRgn(IntPtr h, IntPtr rgn, bool redraw);
    [DllImport("gdi32.dll")] static extern IntPtr CreateRectRgn(int l, int t, int r, int b);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vk);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint vk);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
    const int EX = -20, TOPMOST = 0x8, TRANSPARENT = 0x20, LAYERED = 0x80000;
    static IntPtr Pm() { try { return SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch { return IntPtr.Zero; } }  // per-monitor v2
    static void Back(IntPtr old) { if (old != IntPtr.Zero) try { SetThreadDpiAwarenessContext(old); } catch { } }

    static readonly string[] Browsers = { "whale", "chrome", "msedge" };
    static readonly Dictionary<uint, bool> PidOk = new Dictionary<uint, bool>();
    // PiP windows: the browsers' visible top-level windows that stay on top (a normal browser window never does)
    public static List<IntPtr> Find() {
        var r = new List<IntPtr>();
        EnumWindows((h, l) => {
            if (!IsWindowVisible(h) || IsIconic(h) || (GetWindowLong(h, EX) & TOPMOST) == 0) return true;
            var c = new StringBuilder(64); GetClassName(h, c, 64);
            if (c.ToString() != "Chrome_WidgetWin_1") return true;
            uint pid; GetWindowThreadProcessId(h, out pid);
            bool ok;
            if (!PidOk.TryGetValue(pid, out ok)) {
                try { ok = Array.IndexOf(Browsers, Process.GetProcessById((int)pid).ProcessName.ToLowerInvariant()) >= 0; } catch { ok = false; }
                PidOk[pid] = ok;
            }
            if (ok) r.Add(h);
            return true;
        }, IntPtr.Zero);
        return r;
    }
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    public static string Title(IntPtr h) { var s = new StringBuilder(256); GetWindowText(h, s, 256); return s.ToString(); }
    public static int[] Size(IntPtr h) { var o = Pm(); try { RECT r; GetWindowRect(h, out r); return new[] { r.L, r.T, r.R - r.L, r.B - r.T }; } finally { Back(o); } }

    static readonly Dictionary<IntPtr, int> Orig = new Dictionary<IntPtr, int>();
    // opacity 255 and no click-through = the window's own style back. Checked against what it has every time (the browser
    // may set its style again), written only when it differs
    public static void Look(IntPtr h, int alpha, bool through) {
        int cur = GetWindowLong(h, EX);
        if (!Orig.ContainsKey(h)) Orig[h] = cur;
        int o = Orig[h];
        bool plain = alpha >= 255 && !through;
        int want = plain ? o : (o | LAYERED | TRANSPARENT) & ~(through ? 0 : TRANSPARENT);
        if (cur != want) SetWindowLong(h, EX, want);
        if ((want & LAYERED) == 0) return;
        byte a = (byte)(plain ? 255 : Math.Max(1, Math.Min(255, alpha)));
        uint k, fl; byte ca;
        if (cur != want || !GetLayeredWindowAttributes(h, out k, out ca, out fl) || ca != a || (fl & 2) == 0)
            SetLayeredWindowAttributes(h, 0, a, 2);  // LWA_ALPHA
    }
    // the top `top` pixels cut off (the browser's bar) · 0 = whole again
    public static void Crop(IntPtr h, int top) {
        var o = Pm();
        try {
            RECT r, b; GetWindowRect(h, out r);
            int w = r.R - r.L, hh = r.B - r.T, k = GetWindowRgnBox(h, out b);  // 0 = no region
            if (top <= 0) { if (k != 0) SetWindowRgn(h, IntPtr.Zero, true); return; }
            if (k == 0 || b.L != 0 || b.T != top || b.R != w || b.B != hh) SetWindowRgn(h, CreateRectRgn(0, top, w, hh), true);
        } finally { Back(o); }
    }
    public static void Forget() { foreach (var h in new List<IntPtr>(Orig.Keys)) if (!IsWindow(h)) Orig.Remove(h); Unsized.RemoveWhere(h => !IsWindow(h)); }
    public static void RestoreAll() { CopyOff(); foreach (var h in new List<IntPtr>(Orig.Keys)) if (IsWindow(h)) { Look(h, 255, false); Crop(h, 0); Sizable(h, true); } }

    // The browser's own resize border (user 2026-12-02: "세로만 늘리면 세로만, 가로만 늘리면 가로만 — 이렇게 안 되게"): it sizes
    // the window freely, so on our PiP window it is taken off (WS_THICKFRAME — checked: size and picture stay, the browser
    // does not put it back) and the page's edges resize it at 16:9 instead. Given back when the window is not ours.
    static readonly HashSet<IntPtr> Unsized = new HashSet<IntPtr>();
    public static void Sizable(IntPtr h, bool on) {
        if (on && !Unsized.Contains(h)) return;
        int st = GetWindowLong(h, -16), want = on ? st | 0x40000 : st & ~0x40000;
        if (st != want) { SetWindowLong(h, -16, want); SetWindowPos(h, IntPtr.Zero, 0, 0, 0, 0, 0x1 | 0x2 | 0x4 | 0x10 | 0x20); }
        if (on) Unsized.Remove(h); else Unsized.Add(h);
    }

    // The bar can't be cut (user report 2026-12-02): Chromium draws through DirectComposition, which a window region does
    // not clip. Instead the PiP window goes see-through (alpha 1 — it still takes the clicks and keeps drawing) and a window
    // of ours right under it shows its picture below the bar (a DWM thumbnail — checked: full picture, video moving).
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateWindowEx(int ex, string cls, string name, uint style, int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr inst, IntPtr p);
    [DllImport("dwmapi.dll")] static extern int DwmRegisterThumbnail(IntPtr dst, IntPtr src, out IntPtr t);
    [DllImport("dwmapi.dll")] static extern int DwmUpdateThumbnailProperties(IntPtr t, ref THUMB p);
    [DllImport("dwmapi.dll")] static extern int DwmUnregisterThumbnail(IntPtr t);
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int v, int size);
    [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint f);
    // the mouse is over window h (its invisible border too) — not over another window next to it
    public static bool Under(IntPtr h) { var o = Pm(); try { POINT p; GetCursorPos(out p); return GetAncestor(WindowFromPoint(p), 2) == h; } finally { Back(o); } }
    [StructLayout(LayoutKind.Sequential)] struct THUMB { public int flags; public RECT dst; public RECT src; public byte op; public bool vis; public bool clientOnly; }
    // the client area: screen x, y, width, height, and x, y inside the window rect (real px)
    public static int[] Client(IntPtr h) {
        var o = Pm();
        try { RECT w, c; GetWindowRect(h, out w); GetClientRect(h, out c); var p = new POINT(); ClientToScreen(h, ref p); return new[] { p.X, p.Y, c.R, c.B, p.X - w.L, p.Y - w.T }; }
        finally { Back(o); }
    }
    static IntPtr copyWin, thumb, thumbSrc;
    static int[] copyAt = new int[5];
    static byte copyA;
    // the PiP window h shown from `bar` px below its client top, at that place, right under it, opacity alpha
    public static void Copy(IntPtr h, int bar, byte alpha) {
        var o = Pm();  // made and placed per-monitor aware: real px like the PiP window's
        try {
            if (copyWin == IntPtr.Zero) {  // a plain popup that never takes the mouse or the focus
                copyWin = CreateWindowEx(LAYERED | TRANSPARENT | TOPMOST | 0x80 | 0x08000000, "Static", "", 0x80000000, 0, 0, 10, 10, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
                copyA = 0; copyAt = new int[5];
                int round = 2;  // Windows 11's own round corners (user request 2026-12-02 — the copy had square ones)
                DwmSetWindowAttribute(copyWin, 33, ref round, 4);
            }
            if (thumb != IntPtr.Zero && thumbSrc != h) { DwmUnregisterThumbnail(thumb); thumb = IntPtr.Zero; }
            if (thumb == IntPtr.Zero) { if (DwmRegisterThumbnail(copyWin, h, out thumb) != 0) { thumb = IntPtr.Zero; return; } thumbSrc = h; copyAt = new int[5]; }
            int[] c = Client(h);
            int w = c[2], hh = c[3] - bar, top = bar;  // the page exactly: bar = client height − the page's (any screen scale)
            if (w < 20 || hh < 20) return;
            var at = new[] { c[0], c[1] + top, w, hh, c[5] + top };
            if (at[0] != copyAt[0] || at[1] != copyAt[1] || at[2] != copyAt[2] || at[3] != copyAt[3] || at[4] != copyAt[4]) {
                var p = new THUMB { flags = 1 | 2 | 4 | 8, op = 255, vis = true };
                p.dst.L = 0; p.dst.T = 0; p.dst.R = w; p.dst.B = hh;
                p.src.L = c[4]; p.src.T = c[5] + top; p.src.R = c[4] + w; p.src.B = c[5] + top + hh;
                DwmUpdateThumbnailProperties(thumb, ref p);
                copyAt = at;
            }
            SetWindowPos(copyWin, h, at[0], at[1], w, hh, 0x10 | 0x40);  // just under the PiP window · no activate · show
            if (alpha != copyA) { SetLayeredWindowAttributes(copyWin, 0, alpha, 2); copyA = alpha; }
        } finally { Back(o); }
    }
    // the PiP window kept at the video's shape (user request 2026-12-02: "영상 비율 맞춰서" — it was resized freely and the
    // video got black sides): once the mouse is let go after a resize, the side not dragged follows — a width change sets
    // the height, a height-only change sets the width. The top-left corner stays where it is.
    static int[] fitSize;
    static IntPtr fitFor;
    public static void Fit(IntPtr h, int bar, double ratio) {
        if (LeftDown()) return;
        var o = Pm();
        try {
            RECT r; GetWindowRect(h, out r);
            int W = r.R - r.L, H = r.B - r.T;
            if (fitFor == h && fitSize != null && fitSize[0] == W && fitSize[1] == H) return;
            bool wide = fitFor != h || fitSize == null || fitSize[0] != W;
            int[] c = Client(h);
            int cw = c[2], ch = c[3] - bar, nw = cw, nh = ch;
            if (wide) nh = (int)Math.Round(cw / ratio); else nw = (int)Math.Round(ch * ratio);
            if (Math.Abs(nh - ch) > 1 || Math.Abs(nw - cw) > 1) {
                SetWindowPos(h, IntPtr.Zero, 0, 0, W + nw - cw, H + nh - ch, 0x2 | 0x4 | 0x10);  // no move · no z-order · no activate
                GetWindowRect(h, out r);
            }
            fitFor = h; fitSize = new[] { r.R - r.L, r.B - r.T };
        } finally { Back(o); }
    }
    public static void CopyOff() {
        if (thumb != IntPtr.Zero) { DwmUnregisterThumbnail(thumb); thumb = IntPtr.Zero; thumbSrc = IntPtr.Zero; }
        if (copyWin != IntPtr.Zero) ShowWindow(copyWin, 0);
    }
    public static int[] Cursor() { var o = Pm(); try { POINT p; GetCursorPos(out p); return new[] { p.X, p.Y }; } finally { Back(o); } }
    public static bool LeftDown() { return (GetAsyncKeyState(1) & 0x8000) != 0; }
    public static void MoveTo(IntPtr h, int x, int y) { var o = Pm(); try { SetWindowPos(h, IntPtr.Zero, x, y, 0, 0, 0x1 | 0x4 | 0x10); } finally { Back(o); } }
    public static void Place(IntPtr h, int x, int y, int w, int hh) { var o = Pm(); try { SetWindowPos(h, IntPtr.Zero, x, y, w, hh, 0x4 | 0x10); } finally { Back(o); } }
}
public class OvWin {
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int idx);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int idx, int val);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    public static uint ForegroundPid() { uint pid; GetWindowThreadProcessId(GetForegroundWindow(), out pid); return pid; }
    public static void KeepOnTop(IntPtr h) { SetWindowPos(h, new IntPtr(-1), 0, 0, 0, 0, 0x1 | 0x2 | 0x10); }  // HWND_TOPMOST · 크기·위치 그대로 · 초점 안 뺏음
}
'@

$GWL_EXSTYLE = -20
$WS_EX_TRANSPARENT = 0x20; $WS_EX_TOOLWINDOW = 0x80; $WS_EX_LAYERED = 0x80000; $WS_EX_NOACTIVATE = 0x8000000

# 오버레이 버전 (user request 2026-11-19): the player compares it (/ovprograms ver) with this file in its own tools/ folder
# and asks for the new zip when the running one is older — bump it with every change of this file
$OV_VER = 11   # 3: a newer bat replaces a running older overlay by itself · 4: parts (names, side by side) · 5: no terminal window (conhost --headless) · 6: negative x kept (no jump back to the middle) · width grows both sides · 7: place = centre, fitted to its monitor (4K · wide · dual) · 가로 폭 in % of the monitor · 정렬 · /frame (구역 표시) · 8: updates itself from music_front main (start · hourly) · 9: owner — only the page that turned it on is shown · 10: 영상 오버레이 — while the player's PiP is open: that window see-through with a copy of it under it minus the browser's bar (DWM thumbnail), opacity · click-through + the page's lock button, resized at 16:9 by the picture's edges, dragged by the video · 11: '앞에 있을 때만' (target) hides the 영상 오버레이 too
# data folder overlay\: next to tools\ in the player repo; next to this file elsewhere (가사 오버레이 켜기.bat puts it in
# %USERPROFILE%\MusicPlayerOverlay — play_engine.js ovBat), so a new version of this file keeps the settings
$script:Root = if ((Split-Path -Leaf $PSScriptRoot) -eq 'tools') { Split-Path -Parent $PSScriptRoot } else { $PSScriptRoot }
$script:NowFile = if ($NowFile) { $NowFile } else { Join-Path $script:Root 'overlay\now_playing.json' }
$script:CfgFile = if ($CfgFile) { $CfgFile } else { Join-Path $script:Root 'overlay\lyrics_overlay.json' }
$script:ProgFile = Join-Path (Split-Path $script:NowFile) 'overlay_programs.json'
try { New-Item -ItemType Directory -Force (Split-Path $script:ProgFile) | Out-Null } catch {}  # WEB\overlay is not in the zip/git
$STALE_MS = 15000   # 플레이어가 5초마다 알려 줌 → 이만큼 소식이 없으면 닫힌 것으로 보고 숨김
$EDIT_MS = 8000     # 설정 창이 3초마다 '열려 있음'을 알려 줌 → 이만큼 소식이 없으면 닫힌 것으로
$UTF8 = New-Object Text.UTF8Encoding $false

# ---- 설정 (⚙ 설정 창에서 바꿈 · 위치는 끌어 옮길 때 이 창이 씀) — 서버 web_api\lyrics_overlay_files.py 와 같은 기본값 ----
$DEFAULTS = @{ x = -1; y = -1; cx = $null; width = 1100; width_pct = $null; align = 'center'; size = 22; info_size = 12; outline = 2; opacity = 100; clickthrough = $false; target = 'ffxiv_dx11'; info = $true; editing_at = 0; quit_at = 0; enabled = $true; font_bold_ja = $false; font_bold_etc = $false; font_ja = ''; font_etc = ''; owner = ''; v_opacity = 100; v_clickthrough = $false }  # v_*: 영상 오버레이 — on while the player's PiP is open (user request 2026-12-02)
$script:cfg = $DEFAULTS.Clone()
$script:cfgWrite = [datetime]::MinValue
function Read-Json($path) { [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8).TrimStart([char]0xFEFF) | ConvertFrom-Json }
function Read-Cfg {  # 파일이 바뀌었으면 읽어서 반영 → 바뀌었으면 $true
    try {
        $t = [IO.File]::GetLastWriteTimeUtc($script:CfgFile)
        if ($t -eq $script:cfgWrite) { return $false }
        $saved = Read-Json $script:CfgFile
        $script:cfgWrite = $t
        foreach ($k in @($DEFAULTS.Keys)) { $script:cfg[$k] = $(if ($null -ne $saved.$k) { $saved.$k } else { $DEFAULTS[$k] }) }
        return $true
    } catch { return $false }  # 아직 없음 · 화면이 막 쓰는 중
}
function Update-CfgFile($patch) {  # 이 창이 바꾼 값만 파일에 (다른 설정은 화면이 쓴 그대로)
    if ($Test) { return }
    try {
        $d = [ordered]@{}
        foreach ($k in $DEFAULTS.Keys) { $d[$k] = $script:cfg[$k] }
        if (Test-Path $script:CfgFile) { (Read-Json $script:CfgFile).PSObject.Properties | ForEach-Object { $d[$_.Name] = $_.Value } }
        foreach ($k in $patch.Keys) { $d[$k] = $patch[$k] }
        New-Item -ItemType Directory -Force (Split-Path $script:CfgFile) | Out-Null
        [IO.File]::WriteAllText($script:CfgFile, ($d | ConvertTo-Json), $UTF8)
        $script:cfgWrite = [IO.File]::GetLastWriteTimeUtc($script:CfgFile)
    } catch {}
}
[void](Read-Cfg)
function Get-Epoch { [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() }
function Test-Editing { ((Get-Epoch) - [double]$script:cfg.editing_at) -lt $EDIT_MS }   # 설정 창이 열려 있음
$script:editing = Test-Editing

# ---- 자동 업데이트 (user request 2026-11-20: like the extension, the overlay takes its program from the public music_front repo
# by itself) — at every start (bat · [오버레이] button link) and every hour while running: when main's file has a higher $OV_VER
# it replaces this file and starts it (the newer one tells this one to quit — 한 번만 켜기 below). Not the player repo's own
# tools\ copy (git keeps that one). MPX_OV_SRC: another address (tests only). Offline / no answer in 5 s → goes on as it is.
$OV_SRC = if ($env:MPX_OV_SRC) { $env:MPX_OV_SRC } else { 'https://raw.githubusercontent.com/AILEE126/music_front/main/tools/lyrics_overlay.ps1' }
function Update-Self {
    if ((Split-Path -Leaf $PSScriptRoot) -eq 'tools') { return $false }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $req = [Net.WebRequest]::Create($OV_SRC)
        $req.Timeout = 5000
        $req.CachePolicy = New-Object Net.Cache.RequestCachePolicy([Net.Cache.RequestCacheLevel]::NoCacheNoStore)
        $res = $req.GetResponse()
        try { $new = (New-Object IO.StreamReader($res.GetResponseStream(), [Text.Encoding]::UTF8)).ReadToEnd() } finally { $res.Close() }
        $m = [regex]::Match($new, '\$OV_VER\s*=\s*(\d+)')
        # only a whole, newer overlay that still updates itself
        if (-not $m.Success -or [int]$m.Groups[1].Value -le $OV_VER -or $new -notmatch 'function Update-Self') { return $false }
        [IO.File]::WriteAllText($PSCommandPath, $new.TrimStart([char]0xFEFF).Replace("`r`n", "`n").Replace("`n", "`r`n"), (New-Object Text.UTF8Encoding $true))
        $a = '--headless "{0}" -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "{1}"' -f (Join-Path $PSHOME 'powershell.exe'), $PSCommandPath
        if ($Background) { $a += ' -Background' }
        if ($Test) { $a += ' -Test {0}' -f $Test }
        if ($NowFile) { $a += ' -NowFile "{0}"' -f $NowFile }
        if ($CfgFile) { $a += ' -CfgFile "{0}"' -f $CfgFile }
        Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\conhost.exe') -ArgumentList $a -WindowStyle Hidden
        return $true
    } catch { return $false }
}
if ((-not $Test -or $env:MPX_OV_SRC) -and (Update-Self)) { return }   # the new file runs instead

# ---- 한 번만 켜기 ----
$created = $false
$script:mutex = New-Object System.Threading.Mutex($true, 'MusicManagerLyricsOverlay', [ref]$created)
# 새 버전 (user request 2026-11-19: unzip the new version over the old one and double-click the bat — nothing else): a
# running overlay older than this file is told to quit (quit_at through its own /ovset), and this one takes over once it is gone
if (-not $created -and -not $Test) {
    $old = $null
    try { $old = Invoke-RestMethod -Uri 'http://127.0.0.1:47613/ovprograms' -TimeoutSec 3 } catch {}
    if ($old -and [int]$old.ver -lt $OV_VER) {
        try { Invoke-RestMethod -Uri 'http://127.0.0.1:47613/ovset' -Method Post -Body (@{ quit_at = (Get-Epoch) } | ConvertTo-Json) -TimeoutSec 3 | Out-Null } catch {}
        try { $created = $script:mutex.WaitOne(15000) } catch [System.Threading.AbandonedMutexException] { $created = $true }
    }
}
if (-not $created -and -not $Test) {
    if (-not $Background) { Update-CfgFile @{ enabled = $true } }   # 이미 뒤에서 도는 중: bat·링크로 켰으면 보이기만
    return
}
$script:startedAt = Get-Epoch   # 이보다 나중의 quit_at 을 보면 끝냄
if (-not $Background -and -not $Test) { Update-CfgFile @{ enabled = $true } }   # bat·링크로 켰으면 보이기

# ---- 'musicoverlay:' 링크 등록 (이 컴퓨터 사용자에만 · 이 파일 위치가 바뀌어도 켤 때마다 다시 맞춤) ----
function Register-Link {
    $key = 'HKCU:\Software\Classes\musicoverlay'
    $ps = Join-Path $PSHOME 'powershell.exe'
    New-Item -Path "$key\shell\open\command" -Force | Out-Null
    Set-Item -Path $key -Value 'URL:가사 오버레이'
    New-ItemProperty -Path $key -Name 'URL Protocol' -Value '' -PropertyType String -Force | Out-Null
    # conhost --headless: no terminal window left in the taskbar (same as the bat)
    $ch = Join-Path $env:SystemRoot 'System32\conhost.exe'
    Set-Item -Path "$key\shell\open\command" -Value ('"{0}" --headless "{1}" -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "{2}" "%1"' -f $ch, $ps, $PSCommandPath)
}
if (-not $Test) { try { Register-Link } catch {} }

# ---- 창 ----
$w = New-Object System.Windows.Window
$w.Title = '가사 오버레이'
$w.WindowStyle = 'None'; $w.AllowsTransparency = $true; $w.ResizeMode = 'NoResize'
$w.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromArgb(1, 0, 0, 0))  # 눈에 안 보이지만 끌어 옮길 수 있게
$w.Topmost = $true; $w.ShowInTaskbar = $false; $w.SizeToContent = 'Height'
$w.ShowActivated = $false   # 다시 보일 때 게임에서 초점을 뺏지 않음
$w.WindowStartupLocation = 'Manual'
$script:panel = New-Object System.Windows.Controls.StackPanel
$script:panel.Margin = '10,6,10,6'
# 구역 표시 (user request 2026-11-20): a blue dashed line round the window while the player's ⚙ 설정 is open (POST /frame
# every 3 s) — only drawn, the overlay is not forced on and click-through is unchanged (forcing it on looked like a bug, 2026-11-19)
$script:frame = New-Object System.Windows.Shapes.Rectangle
$script:frame.Stroke = (New-Object System.Windows.Media.BrushConverter).ConvertFromString('#3d8bff')
$script:frame.StrokeThickness = 2; $script:frame.StrokeDashArray = (New-Object System.Windows.Media.DoubleCollection (,[double[]](4, 3)))
$script:frame.Visibility = 'Collapsed'
$script:root = New-Object System.Windows.Controls.Grid
[void]$script:root.Children.Add($script:panel); [void]$script:root.Children.Add($script:frame)
$w.Content = $script:root
$script:frameAt = 0
$FRAME_MS = 8000
function Set-Frame {
    $on = ((Get-Epoch) - $script:frameAt) -lt $FRAME_MS
    $vis = $(if ($on) { 'Visible' } else { 'Collapsed' })
    if ($script:frame.Visibility -ne $vis) { $script:frame.Visibility = $vis }
}
# 높이 고정 (user request 2026-11-20): the window is always as tall as the info line + a part name + three lyric lines
# (원문 · 발음 · 번역) at the set sizes, lyrics or not — so the area doesn't jump between songs; more lines (wrapping) still grow it
function Set-MinHeight {
    $o = 2.0 * [Math]::Max(0.0, [double]$script:cfg.outline)
    $s = [Math]::Max(6.0, [double]$script:cfg.size)
    $h = 12.0 + ([Math]::Max(9.0, [Math]::Round($s * 0.5)) * 1.15 + $o) + 3 * ($s * 1.15 + $o)   # 12 = the panel's margin
    if ($script:cfg.info) { $h += [Math]::Max(6.0, [double]$script:cfg.info_size) * 1.15 + $o }
    $script:root.MinHeight = [Math]::Ceiling($h)
}
# 정렬 (user request 2026-11-20): 왼쪽 · 가운데 · 오른쪽 — lines inside the window (and side-by-side parts as a row)
function Get-Align { switch ([string]$script:cfg.align) { 'left' { 'Left' } 'right' { 'Right' } default { 'Center' } } }
# 위치 (user report 2026-11-20, 4K at 175%: the lyrics jumped to odd places on song changes): the place is kept as the lyrics'
# centre (cx) + top (y) in WPF units, and the window is fitted into the monitor holding that centre — never wider than its
# work area (a 3000 wide window on a 2341 wide screen was cut by Windows while the text was laid out for 3000), never off it.
# Works the same on wide screens and on any monitor of several; a monitor change (unplugged, resolution) re-fits it.
$script:dpiK = 1.0   # WPF unit → screen pixel (this process is system-DPI aware: Forms.Screen gives pixels)
try { $g = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $script:dpiK = $g.DpiX / 96.0; $g.Dispose() } catch {}
function Get-WorkArea($cx, $cy) {  # the work area (WPF units) of the monitor nearest to that point · $null = the main one
    $s = $(if ($null -eq $cx) { [System.Windows.Forms.Screen]::PrimaryScreen }
           else { [System.Windows.Forms.Screen]::FromPoint((New-Object System.Drawing.Point ([int]($cx * $script:dpiK)), ([int]($cy * $script:dpiK)))) })
    $r = $s.WorkingArea; $k = $script:dpiK
    New-Object System.Windows.Rect ($r.Left / $k), ($r.Top / $k), ($r.Width / $k), ($r.Height / $k)
}
function Get-ScreensKey { ([System.Windows.Forms.Screen]::AllScreens | ForEach-Object { "$($_.Bounds)" }) -join ';' }
$script:screensKey = Get-ScreensKey
function Set-Place {  # 위치·폭 (x·y 가 둘 다 -1 이면 화면 아래 가운데 — 설정 창의 '위치 처음으로') · 불투명도는 줄마다 (Add-Line)
    if ($Test) { $w.Width = [Math]::Max(200.0, [double]$script:cfg.width); $w.Left = -30000; $w.Top = -30000; return }
    # only the exact -1,-1 marker resets: a negative x is a real place (monitor left of the main one)
    $reset = [double]$script:cfg.x -eq -1 -and [double]$script:cfg.y -eq -1
    if (-not $reset -and $null -eq $script:cfg.cx) {  # older file: x = the window's left edge, the text was centred on its width
        $script:cfg.cx = [int]([double]$script:cfg.x + [Math]::Max(200.0, [double]$script:cfg.width) / 2); Update-CfgFile @{ cx = $script:cfg.cx }
    }
    $wa = $(if ($reset) { Get-WorkArea $null $null } else { Get-WorkArea ([double]$script:cfg.cx) ([double]$script:cfg.y) })
    # 가로 폭 = % of the monitor it is on (user request 2026-11-20: a number didn't fit 4K · wide · dual screens alike);
    # an older file's number becomes its share of this monitor once
    if ($null -eq $script:cfg.width_pct) {
        $script:cfg.width_pct = [int][Math]::Min(100, [Math]::Max(20, [Math]::Round([double]$script:cfg.width / $wa.Width * 20) * 5))
        Update-CfgFile @{ width_pct = $script:cfg.width_pct }
    }
    $ww = [Math]::Max(200.0, $wa.Width * [Math]::Min(100.0, [Math]::Max(10.0, [double]$script:cfg.width_pct)) / 100.0)
    $w.Width = $ww
    if ($reset) { $w.Left = $wa.Left + ($wa.Width - $ww) / 2; $w.Top = $wa.Bottom - 260; return }
    # 가로 폭 grows both sides (user request 2026-11-20) — the centre stays; kept inside the monitor
    $w.Left = [Math]::Min([Math]::Max([double]$script:cfg.cx - $ww / 2, $wa.Left), $wa.Right - $ww)
    $w.Top = [Math]::Min([Math]::Max([double]$script:cfg.y, $wa.Top), $wa.Bottom - 40)
}
Set-Place
Set-MinHeight

function Get-Hwnd { (New-Object System.Windows.Interop.WindowInteropHelper $w).Handle }
function Set-ExStyle {  # 작업 전환(Alt+Tab)에 안 보이고, 눌러도 게임에서 초점을 뺏지 않음 · 클릭 통과 (설정 창이 열려 있으면 끔 — 옮길 수 있게)
    $h = Get-Hwnd
    if ($h -eq [IntPtr]::Zero) { return }
    $ex = [OvWin]::GetWindowLong($h, $GWL_EXSTYLE) -bor $WS_EX_TOOLWINDOW -bor $WS_EX_NOACTIVATE -bor $WS_EX_LAYERED
    if ($script:cfg.clickthrough -and -not $script:editing) { $ex = $ex -bor $WS_EX_TRANSPARENT } else { $ex = $ex -band (-bnot $WS_EX_TRANSPARENT) }
    [void][OvWin]::SetWindowLong($h, $GWL_EXSTYLE, $ex)
}

# ---- 앞에 있는 프로그램 (붙일 프로그램이 켜져 있으면 그 창이 앞에 있을 때만 보임) ----
$script:pidName = @{}
function Get-PidName([uint32]$id) {
    if (-not $script:pidName.ContainsKey($id)) { $script:pidName[$id] = (Get-Process -Id $id -ErrorAction SilentlyContinue).ProcessName }
    $script:pidName[$id]
}
$script:targetRunning = $false
function Test-ShowNow {
    $t = ([string]$script:cfg.target) -replace '\.exe$', ''
    if (-not $t -or -not $script:targetRunning) { return $true }   # 프로그램을 안 정했거나 꺼져 있으면 늘 보임
    $fg = [OvWin]::ForegroundPid()
    if ($fg -eq $PID) { return $true }                              # 이 창을 잡아 옮기는 중
    (Get-PidName $fg) -eq $t
}
# 영상 오버레이 too (user request 2026-12-05: "앞에 있을 때만 보이기가 영상에도 적용되게") — the PiP window itself in front counts
$script:pipHidden = $false
function Test-ShowPip { (Test-ShowNow) -or $script:pipBar.ContainsKey([OvWin]::GetForegroundWindow()) }
function Write-Programs {  # 창이 떠 있는 프로그램 목록 → 설정 창의 '붙일 프로그램' 고르기
    if ($Test -and -not $NowFile) { return }
    try {
        $list = @(Get-Process | Where-Object { $_.MainWindowTitle -and $_.Id -ne $PID } | Sort-Object ProcessName -Unique |
            ForEach-Object { [ordered]@{ exe = $_.ProcessName; title = $_.MainWindowTitle } })
        [IO.File]::WriteAllText($script:ProgFile, (ConvertTo-Json -InputObject $list -Depth 3), $UTF8)
    } catch {}
}

# ---- 글자: 테두리를 그리기 위해 글자를 도형으로 바꿔 검은 선(두께 = 설정의 테두리) 위에 채움 ----
# 플레이어가 밝은 화면이면 (now.light — user request 2026-11-18) 흰 테두리 + 어두운 글자, 보컬 색은 플레이어처럼 62% 로 어둡게
function Get-Light { [bool]($script:now -and $script:now.light) }
function Get-TextBrush { if (Get-Light) { (New-Object System.Windows.Media.BrushConverter).ConvertFromString('#323238') } else { [System.Windows.Media.Brushes]::White } }
function New-Brush($colors) {
    $cs = @($colors | Where-Object { $_ -match '^#[0-9a-fA-F]{6}$' })
    if (Get-Light) { $cs = @($cs | ForEach-Object { $c = $_; '#' + ((1, 3, 5 | ForEach-Object { '{0:x2}' -f [int]([Convert]::ToInt32($c.Substring($_, 2), 16) * 0.62) }) -join '') }) }
    if ($cs.Count -eq 0) { return (Get-TextBrush) }
    if ($cs.Count -eq 1) { return (New-Object System.Windows.Media.BrushConverter).ConvertFromString($cs[0]) }
    $g = New-Object System.Windows.Media.LinearGradientBrush
    $g.StartPoint = '0,0'; $g.EndPoint = '0,1'
    for ($i = 0; $i -lt $cs.Count; $i++) {  # 여러 보컬(듀엣·합창): 위→아래 그라데이션 (플레이어와 같음)
        $g.GradientStops.Add((New-Object System.Windows.Media.GradientStop ([System.Windows.Media.ColorConverter]::ConvertFromString($cs[$i])), ($i / ($cs.Count - 1))))
    }
    $g
}
$script:font = New-Object System.Windows.Media.FontFamily 'Malgun Gothic'
# kana · kanji with no 일본어 글꼴 picked: Yu Gothic (user request 2026-11-19) — Malgun Gothic draws kana tiny and has only
# Korean hanja, so kanji and kana came out in different sizes
$script:fontJa = New-Object System.Windows.Media.FontFamily 'Yu Gothic, Meiryo, Malgun Gothic'
# 글꼴 (user request 2026-11-18): the player's ⚙ 글꼴 picks — font_ja (kana · kanji, Chinese hanzi too) and font_etc (the rest)
# name font files the player sent to /font (overlay\fonts, ttf/otf — WPF reads no woff). '' or a missing file = Malgun Gothic
$script:fontDir = Join-Path (Split-Path $script:CfgFile) 'fonts'
$script:fontCache = @{}
function Get-OvFont([string]$file) {
    if (-not $file) { return $script:font }
    if ($script:fontCache.ContainsKey($file)) { return $script:fontCache[$file] }
    $p = Join-Path $script:fontDir $file
    if (-not (Test-Path $p)) { return $script:font }   # not kept: the player sends it soon
    $f = $script:font
    try {
        $name = @((New-Object System.Windows.Media.GlyphTypeface([Uri]$p)).Win32FamilyNames.Values)[0]
        $f = New-Object System.Windows.Media.FontFamily((New-Object Uri(($script:fontDir.TrimEnd('\') + '\'))), "./#$name, Malgun Gothic")
    } catch {}
    $script:fontCache[$file] = $f
    $f
}
# Japanese runs (same ranges as the player's font_setting.js): drawn with the Japanese pick
$JA_RE = '(?:[\u3000-\u30FF\u31F0-\u31FF\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF\uFF00-\uFFEF]|[\uD840-\uD8BF][\uDC00-\uDFFF])+'
# the text as WPF draws it (fonts by script, weights) — Add-Line draws it, Get-TextWidth measures a column (Show-Now)
function New-Ft($text, [double]$size, $brush, $weight) {
    $etc = Get-OvFont ([string]$script:cfg.font_etc); $ja = $(if ([string]$script:cfg.font_ja) { Get-OvFont ([string]$script:cfg.font_ja) } else { $script:fontJa })
    # 굵기 (user request 2026-11-19): a picked font is drawn at its own weight (WPF fakes bold for a one-weight font) unless
    # the player's ⚙ 글꼴 '굵게' is on for that pick
    $normal = [System.Windows.FontWeights]::Normal
    $wEtc = $(if ([string]$script:cfg.font_etc -and -not $script:cfg.font_bold_etc) { $normal } else { $weight })
    $wJa = $(if ([string]$script:cfg.font_ja -and -not $script:cfg.font_bold_ja) { $normal } else { $weight })
    $tf = New-Object System.Windows.Media.Typeface($etc, [System.Windows.FontStyles]::Normal, $wEtc, [System.Windows.FontStretches]::Normal)
    $ft = New-Object System.Windows.Media.FormattedText($text, [Globalization.CultureInfo]::CurrentUICulture, [System.Windows.FlowDirection]::LeftToRight, $tf, $size, $brush)
    foreach ($m in [regex]::Matches([string]$text, $JA_RE)) {
        if ($ja -ne $etc) { $ft.SetFontFamily($ja, $m.Index, $m.Length) }
        if ($wJa -ne $wEtc) { $ft.SetFontWeight($wJa, $m.Index, $m.Length) }
    }
    # fixed line height (user request 2026-11-19): the font's own was taller for lines with Yu Gothic (Japanese) than Malgun
    # Gothic ones, so the gap after a Japanese line looked wider; 1.15 × size = tighter and the same for every line
    $ft.LineHeight = $size * 1.15
    $ft
}
function Get-TextWidth($text, [double]$size, $weight) { (New-Ft $text $size (Get-TextBrush) $weight).WidthIncludingTrailingWhitespace }
# $parent / $maxW: a column of the side-by-side parts (Show-Now) — the line centred in that column's width
function Add-Line($text, [double]$size, $brush, [double]$opacity, $weight, $parent = $null, [double]$maxW = 0) {
    $o = [Math]::Max(0.0, [double]$script:cfg.outline)
    $ft = New-Ft $text $size $brush $weight
    $ft.MaxTextWidth = $(if ($maxW -gt 0) { [Math]::Max(30.0, $maxW) } else { [Math]::Max(50.0, $w.Width - 20.0 - 2.0 * $o) }); $ft.TextAlignment = (Get-Align)
    $geo = $ft.BuildGeometry((New-Object System.Windows.Point($o, $o)))
    $box = New-Object System.Windows.Controls.Grid
    $box.Width = $ft.MaxTextWidth + 2 * $o; $box.Height = $ft.Height + 2 * $o; $box.Tag = $text
    # 불투명도: outline + letters turn see-through as one layer ($grp). The opaque white copy under the letters (2026-11-18)
    # was dropped — it stayed white at any opacity (user report 2026-11-19)
    $a = $opacity * [Math]::Max(0.1, [Math]::Min(1.0, [double]$script:cfg.opacity / 100.0))
    $grp = New-Object System.Windows.Controls.Grid
    $grp.Opacity = $a
    [void]$box.Children.Add($grp)
    if ($o -gt 0) {
        $edge = New-Object System.Windows.Shapes.Path
        $edge.Data = $geo; $edge.Stroke = $(if (Get-Light) { [System.Windows.Media.Brushes]::White } else { [System.Windows.Media.Brushes]::Black }); $edge.StrokeThickness = 2 * $o; $edge.StrokeLineJoin = 'Round'
        [void]$grp.Children.Add($edge)
    }
    $fill = New-Object System.Windows.Shapes.Path
    $fill.Data = $geo; $fill.Fill = $brush
    [void]$grp.Children.Add($fill)
    [void]$(if ($parent) { $parent } else { $script:panel }).Children.Add($box)
}
function Show-Now {
    $script:panel.Children.Clear()
    $d = $script:now
    $s = [Math]::Max(6.0, [double]$script:cfg.size)
    $white = Get-TextBrush
    $alive = $d -and ((Get-Epoch) - [double]$d.at) -lt $STALE_MS
    if (-not $alive) {  # 재생 중인 곡이 없음: 설정 창이 열려 있을 때만 위치를 잡을 글자
        if ($script:editing) { Add-Line '가사 오버레이 — 끌어서 옮기세요' $s $white 1 ([System.Windows.FontWeights]::Bold) }
        return
    }
    if ($script:cfg.info -and $d.title) {
        # 곡 정보 줄 글자 크기: its own setting (user request 2026-11-19, was size × 0.55)
        Add-Line ($(if ($d.artist) { "$($d.title) — $($d.artist)" } else { $d.title })) ([Math]::Max(6.0, [double]$script:cfg.info_size)) $white 0.9 ([System.Windows.FontWeights]::SemiBold)
    }
    # 파트 (user request 2026-11-19): the part's name small above its lyrics, in the part's colors. Several singers at once
    # (cols) = side by side, each column centred on its own, a gap between, no '／'; a column is as wide as its longest line
    $ps = [Math]::Max(9.0, [Math]::Round($s * 0.5))
    $cols = @($d.cols | Where-Object { $_ })
    if ($cols.Count -gt 1) {
        $o = [Math]::Max(0.0, [double]$script:cfg.outline)
        $gap = $s * 1.5
        $cw = [Math]::Max(50.0, ($w.Width - 20.0 - $gap * ($cols.Count - 1)) / $cols.Count - 2.0 * $o)
        $row = New-Object System.Windows.Controls.StackPanel
        $row.Orientation = 'Horizontal'; $row.HorizontalAlignment = (Get-Align)
        for ($k = 0; $k -lt $cols.Count; $k++) {
            $c = $cols[$k]; $ls = @(Get-Shown $c.lines $d)
            $nat = ($ls | ForEach-Object { Get-TextWidth $_.text $s ([System.Windows.FontWeights]::Bold) } | Measure-Object -Maximum).Maximum
            if ($c.name) { $nat = [Math]::Max([double]$nat, (Get-TextWidth $c.name $ps ([System.Windows.FontWeights]::Bold))) }
            $mw = [Math]::Min($cw, [double]$nat + 2.0)
            $col = New-Object System.Windows.Controls.StackPanel
            if ($k -gt 0) { $col.Margin = "$gap,0,0,0" }
            if ($c.name) { Add-Line $c.name $ps (New-Brush $c.pcolors) 0.9 ([System.Windows.FontWeights]::Bold) $col $mw }
            Add-Lyrics $ls $s (New-Brush $c.colors) $col $mw
            [void]$row.Children.Add($col)
        }
        [void]$script:panel.Children.Add($row)
        return
    }
    if ($d.part -and $d.part.name) { Add-Line $d.part.name $ps (New-Brush $d.part.colors) 0.9 ([System.Windows.FontWeights]::Bold) }
    Add-Lyrics @(Get-Shown $d.lines $d) $s (New-Brush $d.colors)
}
# the lines the player asked for (발음 · 번역 checks; other-language lines come already picked)
function Get-Shown($lines, $d) { @($lines) | Where-Object { $_ -and ($_.role -eq 'o' -or $_.role -eq 'x' -or ($_.role -eq 'r' -and $d.show_r) -or ($_.role -eq 't' -and $d.show_t)) } }
function Add-Lyrics($ls, [double]$s, $brush, $parent = $null, [double]$maxW = 0) {
    foreach ($l in @($ls)) {
        # every lyric line one size (user request 2026-11-19 — a Korean- or English-only song = the Japanese line's size)
        if ($l.role -eq 'o') { Add-Line $l.text $s $brush 1 ([System.Windows.FontWeights]::Bold) $parent $maxW }
        elseif ($l.role -eq 'r') { Add-Line $l.text $s $brush 0.85 ([System.Windows.FontWeights]::SemiBold) $parent $maxW }
        else { Add-Line $l.text $s $brush 1 ([System.Windows.FontWeights]::SemiBold) $parent $maxW }
    }
}

# ---- 플레이어와 주고받는 창구: http://127.0.0.1:47613 (이 PC 안에서만) ----
# User request: the overlay works by just running the bat — the player never asks for a folder
# (a page opened from GitHub can't write files here). The page sends here; this writes the same files as before,
# so the rest of the overlay is unchanged. /now · /ovset (GET/POST) · /ovprograms (an answer = overlay is running) ·
# /fonts · /font (the ⚙ 글꼴 picks' files, 2026-11-18).
$OV_PORT = 47613
$script:http = $null
try { $script:http = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, $OV_PORT); $script:http.Start() } catch { $script:http = $null }
$LATIN1 = [Text.Encoding]::GetEncoding(28591)   # bytes ↔ chars 1:1 (finding the header end in a UTF-8 request)
function Send-Http($s, [string]$body) {
    $b = $UTF8.GetBytes($body)
    $h = "HTTP/1.1 200 OK`r`nContent-Type: application/json; charset=utf-8`r`nContent-Length: $($b.Length)`r`n" +
        "Access-Control-Allow-Origin: *`r`nAccess-Control-Allow-Methods: GET, POST, OPTIONS`r`nAccess-Control-Allow-Headers: Content-Type`r`n" +
        "Access-Control-Allow-Private-Network: true`r`nConnection: close`r`n`r`n"   # Chrome asks this for a public page → this PC
    $hb = [Text.Encoding]::ASCII.GetBytes($h)
    $s.Write($hb, 0, $hb.Length); if ($b.Length) { $s.Write($b, 0, $b.Length) }
}
function Read-Http($s) {  # → @{ method; path; query; body } (+ ms · start · len: the raw body, for /font)
    $buf = New-Object byte[] 65536; $ms = New-Object IO.MemoryStream; $end = -1; $len = 0
    while ($true) {
        $n = $s.Read($buf, 0, $buf.Length); if ($n -le 0) { break }
        $ms.Write($buf, 0, $n)
        if ($end -lt 0) {   # header not found yet — decoded only until then (a font body is MBs)
            $txt = $LATIN1.GetString($ms.GetBuffer(), 0, [int]$ms.Length)
            $end = $txt.IndexOf("`r`n`r`n")
            if ($end -ge 0 -and $txt.Substring(0, $end) -match '(?im)^content-length:\s*(\d+)') { $len = [int]$Matches[1] }
        }
        if ($end -ge 0 -and $ms.Length -ge $end + 4 + $len) { break }
    }
    if ($end -lt 0) { return $null }
    $first = ($txt.Substring(0, $txt.IndexOf("`r`n")) -split ' ')
    $path = ($first[1] -split '\?')[0]
    @{ method = $first[0]; path = $path; query = (@($first[1] -split '\?', 2) + '')[1]; ms = $ms; start = $end + 4; len = $len
       body = $(if ($path -eq '/font') { '' } else { $UTF8.GetString($ms.GetBuffer(), $end + 4, $len) }) }
}
function Get-CfgJson {  # 기본값 + 설정 파일
    $d = [ordered]@{}
    foreach ($k in $DEFAULTS.Keys) { $d[$k] = $script:cfg[$k] }
    try { (Read-Json $script:CfgFile).PSObject.Properties | ForEach-Object { $d[$_.Name] = $_.Value } } catch {}
    $d
}
function Invoke-Http($r) {
    if ($r.method -eq 'OPTIONS') { return '' }
    $post = $r.method -eq 'POST'
    switch ($r.path) {
        '/now' {
            # owner (user request 2026-11-22): several player pages open → only the one whose [오버레이] turned it on last
            # (its win number); a page without win (older player) still counts
            if ($post) {
                $win = ''; try { $win = [string](($r.body | ConvertFrom-Json).win) } catch {}
                $own = [string](Get-CfgJson).owner
                if (-not $own -or -not $win -or $win -eq $own) { [IO.File]::WriteAllText($script:NowFile, $r.body, $UTF8) }
            }
            return '{"ok":true}'
        }
        '/ovset' {
            $d = Get-CfgJson
            if ($post) {
                ($r.body | ConvertFrom-Json).PSObject.Properties | Where-Object { $DEFAULTS.ContainsKey($_.Name) } | ForEach-Object { $d[$_.Name] = $_.Value }
                [IO.File]::WriteAllText($script:CfgFile, ($d | ConvertTo-Json), $UTF8)
                $script:cfgWrite = [datetime]::MinValue   # the tick re-reads it right away
            }
            return ($d | ConvertTo-Json -Compress)
        }
        '/frame' {   # ⚙ 설정 open: {on: true} every 3 s · {on: false} when it closes (구역 표시, 2026-11-20)
            if ($post) { $script:frameAt = $(if (($r.body | ConvertFrom-Json).on) { Get-Epoch } else { 0 }); Set-Frame }
            return '{"ok":true}'
        }
        '/fonts' {   # font files the player already sent (font_setting.js fontToOverlay)
            $files = @(); try { $files = @(Get-ChildItem $script:fontDir -File -ErrorAction Stop | ForEach-Object { $_.Name }) } catch {}
            return (ConvertTo-Json -InputObject @{ files = $files } -Compress)
        }
        '/font' {    # POST /font?file=<id>.<ttf|otf>, body = the raw file (sent once per file)
            $f = [Uri]::UnescapeDataString(((@($r.query -split '&') | Where-Object { $_ -like 'file=*' } | Select-Object -First 1) -replace '^file=', ''))
            if (-not $post -or $f -notmatch '^[0-9a-f]{12}\.(ttf|otf)$') { return '{"error":"bad font"}' }
            New-Item -ItemType Directory -Force $script:fontDir | Out-Null
            $fs = [IO.File]::Create((Join-Path $script:fontDir $f)); try { $fs.Write($r.ms.GetBuffer(), $r.start, $r.len) } finally { $fs.Close() }
            $script:fontCache.Remove($f); $script:cfgWrite = [datetime]::MinValue   # the tick redraws with it
            return '{"ok":true}'
        }
        '/pip' {     # the player's PiP: {open, w, h, lock} its inside size + the lock button (page px) · {open: false} closed ·
                     # {drag, x, y} move it · {resize: edge, x, y} resize it · GET → {hover, locked} (the page polls it)
            if ($post) {
                $b = $r.body | ConvertFrom-Json
                if ($b.drag) { Start-Drag $b.x $b.y }
                elseif ($b.resize) { Start-Resize ([string]$b.resize) $b.x $b.y }
                elseif ($b.open) { $script:pip = @{ w = [int]$b.w; h = [int]$b.h; fresh = $true; lock = $b.lock } }
                else { $script:pip = $null }
                return '{"ok":true}'
            }
            return '{"hover":' + ([string][bool](Test-OverPip)).ToLower() + ',"locked":' + ([string][bool]$script:cfg.v_clickthrough).ToLower() + '}'
        }
        '/ovprograms' {
            $items = '[]'; try { $items = [IO.File]::ReadAllText($script:ProgFile, [Text.Encoding]::UTF8).TrimStart([char]0xFEFF) } catch {}
            if (-not $items.Trim()) { $items = '[]' }
            return '{"running":true,"ver":' + $OV_VER + ',"items":' + $items + '}'
        }
    }
    '{"error":"unknown"}'
}
function Step-Http {  # called every tick: answer whatever came in (each request is tiny and local)
    if (-not $script:http) { return }
    while ($script:http.Pending()) {
        $c = $script:http.AcceptTcpClient()
        try {
            $c.ReceiveTimeout = 2000; $c.SendTimeout = 2000
            $s = $c.GetStream()
            $r = Read-Http $s
            if ($r) { Send-Http $s (Invoke-Http $r) }
        } catch {} finally { $c.Close() }
    }
}

# ---- 영상 오버레이 (user request 2026-11-28): the player's PiP window (2026-12-02: only it, while it is open) ----
# Whale's PiP has no opacity / click-through and a page can't set them: this program sets them (v_opacity · v_clickthrough —
# ⚙ 설정 › 영상 오버레이, Ctrl+Alt+P) on the browsers' PiP windows, on while the player says its PiP is open (POST /pip), only on that window. The player's
# PiP page tells its inside size (POST /pip): the part of its window above that is the browser's bar → hidden (user request):
# the PiP window itself see-through, a copy of it below the bar shown under it ([PipWin]::Copy — the opacity is the copy's),
# and the page asks to be moved (POST /pip drag) when the video is dragged.
$script:pip = $null      # the player's PiP page: @{ w; h; fresh } · $null = none open
$script:pipBar = @{}     # window → the hidden bar's height (px, below the client top)
$script:copyFor = $null  # the PiP window the copy shows
$script:drag = $null     # while dragging: @{ h; wx; wy; cx; cy }
function Step-Pip {
    [PipWin]::Forget()
    foreach ($k in @($script:pipBar.Keys)) { if (-not [PipWin]::IsWindow($k)) { $script:pipBar.Remove($k) } }
    $found = @([PipWin]::Find())
    # on = the player's PiP is open (user request 2026-12-02: "PiP 켜는 게 곧 영상 오버레이 켜기" — no switch of its own), and only
    # on that window: another browser PiP (a YouTube video's own) is left as the browser made it
    $on = $null -ne $script:pip
    # the window holding the player's page (its title is the player's — '… 음원 플레이어' — tried first): its client width / the
    # page's = the scale (screen × page zoom), its client height − the page's × that = the bar (user report 2026-11-28: sizes
    # compared as they were missed it at 175%)
    if ($on -and $script:pip -and $script:pip.fresh -and $script:pip.w -gt 0) {
        $order = @($found | Sort-Object { -not ([PipWin]::Title($_) -like '*음원 플레이어*') })
        foreach ($h in $order) {
            $c = [PipWin]::Client($h); $k = $c[2] / $script:pip.w; $bar = $c[3] - [int][Math]::Round($script:pip.h * $k)
            if ($k -ge 0.5 -and $k -le 5 -and $bar -ge 0 -and $bar -le 200) { $script:pipBar.Clear(); $script:pipBar[$h] = $bar; $script:pip.fresh = $false; break }
        }
    }
    $copy = $null
    foreach ($h in $found) {
        $ours = $on -and $script:pipBar.ContainsKey($h)
        if ($ours -and $script:pipHidden) { [PipWin]::Look($h, 1, $true); [PipWin]::Sizable($h, $false) }   # target not in front: no copy, clicks go through
        elseif ($ours) { [PipWin]::Look($h, 1, (Get-Through $h)); [PipWin]::Sizable($h, $false); $copy = $h } else { [PipWin]::Look($h, 255, $false); [PipWin]::Sizable($h, $true) }
        [PipWin]::Crop($h, 0)   # a region of an older version
    }
    $script:copyFor = $copy
    if ($copy) { Step-Copy; $script:copyTimer.Start() } else { [PipWin]::CopyOff(); $script:copyTimer.Stop() }
}
# the copy follows the PiP window (moved by its bar, resized) — every 30 ms while one is shown
function Step-Copy {
    $h = $script:copyFor
    if (-not $h -or -not [PipWin]::IsWindow($h)) { [PipWin]::CopyOff(); return }
    $a = [int][Math]::Round([Math]::Max(10, [Math]::Min(100, [double]$script:cfg.v_opacity)) * 2.55)
    [PipWin]::Fit($h, [int]$script:pipBar[$h], 16 / 9)
    [PipWin]::Copy($h, [int]$script:pipBar[$h], [byte]$a)
    [PipWin]::Look($h, 1, (Get-Through $h))
    Watch-Edge
}
# 크기 조절 시작 (user report 2026-12-02: "사이즈 조절이 되고 안 되는 게 랜덤" — the page's 7 px zones were easy to miss, and
# its message came late after a quick press): this watches the button itself every 30 ms — a press over the PiP window
# within a band of its picture's edge (10 page px inside or outside, outside = the window's invisible border) starts the
# 16:9 resize at once. Not while locked, dragged or already resizing.
$script:wasDown = $false
function Watch-Edge {
    $down = [PipWin]::LeftDown(); $was = $script:wasDown; $script:wasDown = $down
    if (-not $down -or $was -or $script:rsz -or $script:drag -or $script:cfg.v_clickthrough) { return }
    $h = $script:copyFor; $b = Get-PipBox
    if (-not $b -or -not [PipWin]::Under($h)) { return }
    $m = [PipWin]::Cursor(); $band = [Math]::Max(8, [int][Math]::Round(10 * $b.k))
    $x = $m[0] - $b.x; $y = $m[1] - $b.y
    if ($x -lt -$band -or $y -lt -$band -or $x -gt $b.w + $band -or $y -gt $b.h + $band) { return }
    $e = ''
    if ($y -lt $band) { $e += 't' } elseif ($y -gt $b.h - $band) { $e += 'b' }
    if ($x -lt $band) { $e += 'l' } elseif ($x -gt $b.w - $band) { $e += 'r' }
    if ($e) { Start-Resize $e $null $null }
}
# 잠금 (user request 2026-12-02: "잠금 상태에서도 마우스 올리면 잠금 버튼은 보이게 — 다시 해제할 수 있도록"): while locked the
# window lets every click through, except over the page's lock button (it tells where — POST /pip lock), so that one
# button can be clicked; the page learns the mouse is over the window from GET /pip (hover) and shows the button then.
function Get-PipBox {   # → x, y of the page's top-left on screen and its scale (real px per page px), or $null
    $h = $script:copyFor
    if (-not $h -or -not $script:pip -or [int]$script:pip.w -le 0 -or -not [PipWin]::IsWindow($h)) { return $null }
    $c = [PipWin]::Client($h)
    $bar = [int]$script:pipBar[$h]
    @{ x = $c[0]; y = $c[1] + $bar; k = $c[2] / [double]$script:pip.w; w = $c[2]; h = $c[3] - $bar }
}
function Test-OverPip {
    $b = Get-PipBox; if (-not $b) { return $false }
    $m = [PipWin]::Cursor()
    $m[0] -ge $b.x -and $m[0] -lt $b.x + $b.w -and $m[1] -ge $b.y -and $m[1] -lt $b.y + $b.h
}
function Get-Through($h) {
    if (-not $script:cfg.v_clickthrough) { return $false }
    $b = Get-PipBox; $l = $script:pip.lock
    if (-not $b -or -not $l) { return $true }
    $m = [PipWin]::Cursor(); $pad = 4
    $over = $m[0] -ge $b.x + [double]$l.x * $b.k - $pad -and $m[0] -le $b.x + ([double]$l.x + [double]$l.w) * $b.k + $pad -and
            $m[1] -ge $b.y + [double]$l.y * $b.k - $pad -and $m[1] -le $b.y + ([double]$l.y + [double]$l.h) * $b.k + $pad
    -not $over
}
# 크기 조절 (user request 2026-12-02: "비율 늘리고 줄일 때 비율 고정으로"): the browser's own resize can't be held to a shape
# from outside, so the page's edges and corners ask for it (POST /pip resize) and this sizes the window at 16:9 while the
# button is down — the opposite side / corner stays put
function Start-Resize($edge, $x, $y) {
    $h = $script:copyFor
    if (-not $h -or -not [PipWin]::LeftDown()) { return }
    $s = [PipWin]::Size($h); $c = [PipWin]::Client($h); $m = [PipWin]::Cursor()
    $near = $null -ne $x -and [Math]::Abs([double]$x - $m[0]) -lt 300 -and [Math]::Abs([double]$y - $m[1]) -lt 300
    $script:rsz = @{ h = $h; e = $edge; x = $s[0]; y = $s[1]; w = $s[2]; ht = $s[3]; cw = $c[2]; ch = $c[3]; bar = [int]$script:pipBar[$h]
        cx = $(if ($near) { [int]$x } else { $m[0] }); cy = $(if ($near) { [int]$y } else { $m[1] }) }
    $script:rszTimer.Start()
}
$script:rsz = $null
$script:rszTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:rszTimer.Interval = [TimeSpan]::FromMilliseconds(15)
$script:rszTimer.Add_Tick({
    $d = $script:rsz
    if (-not $d -or -not [PipWin]::LeftDown() -or -not [PipWin]::IsWindow($d.h)) { $script:rsz = $null; $script:rszTimer.Stop(); return }
    $m = [PipWin]::Cursor(); $dx = $m[0] - $d.cx; $dy = $m[1] - $d.cy; $e = $d.e
    $cw = $d.cw
    if ($e -match 'r') { $cw = $d.cw + $dx } elseif ($e -match 'l') { $cw = $d.cw - $dx }
    elseif ($e -match 'b') { $cw = $d.cw + $dy * 16 / 9 } elseif ($e -match 't') { $cw = $d.cw - $dy * 16 / 9 }
    $cw = [int][Math]::Max(320, $cw)
    $nw = $cw + $d.w - $d.cw; $nh = $d.bar + [int][Math]::Round($cw * 9 / 16) + $d.ht - $d.ch
    $nx = $(if ($e -match 'l') { $d.x + $d.w - $nw } else { $d.x }); $ny = $(if ($e -match 't') { $d.y + $d.ht - $nh } else { $d.y })
    [PipWin]::Place($d.h, $nx, $ny, $nw, $nh)
    Step-Copy
})
$script:copyTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:copyTimer.Interval = [TimeSpan]::FromMilliseconds(30)
$script:copyTimer.Add_Tick({ Step-Copy })
# drag: the window follows the mouse until the button is let go. From where the press was (the page's screen point) —
# the request comes a moment later; a point far off (a monitor at another scale) → the mouse now
function Start-Drag($x, $y) {
    $h = @($script:pipBar.Keys | Where-Object { [PipWin]::IsWindow($_) }) | Select-Object -First 1
    if (-not $h -or -not $script:pip -or -not [PipWin]::LeftDown()) { return }
    $s = [PipWin]::Size($h); $c = [PipWin]::Cursor()
    $near = $null -ne $x -and [Math]::Abs([double]$x - $c[0]) -lt 300 -and [Math]::Abs([double]$y - $c[1]) -lt 300
    $script:drag = @{ h = $h; wx = $s[0]; wy = $s[1]; cx = $(if ($near) { [int]$x } else { $c[0] }); cy = $(if ($near) { [int]$y } else { $c[1] }) }
    $script:dragTimer.Start()
}
$script:dragTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:dragTimer.Interval = [TimeSpan]::FromMilliseconds(15)
$script:dragTimer.Add_Tick({
    $d = $script:drag
    if (-not $d -or -not [PipWin]::LeftDown() -or -not [PipWin]::IsWindow($d.h)) { $script:drag = $null; $script:dragTimer.Stop(); return }
    $c = [PipWin]::Cursor()
    [PipWin]::MoveTo($d.h, $d.wx + $c[0] - $d.cx, $d.wy + $c[1] - $d.cy)
})
function Switch-VThrough {  # Ctrl+Alt+P · tray: the PiP window can't be clicked while it is on
    $script:cfg.v_clickthrough = -not $script:cfg.v_clickthrough
    Update-CfgFile @{ v_clickthrough = [bool]$script:cfg.v_clickthrough }
    $script:vtItem.Checked = [bool]$script:cfg.v_clickthrough
    Step-Pip
}

# 자동 업데이트, 켜져 있는 동안 (한 시간마다): a newer file starts and tells this one to quit
if (-not $Test) {
    $script:updTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:updTimer.Interval = [TimeSpan]::FromHours(1)
    $script:updTimer.Add_Tick({ [void](Update-Self) })
    $script:updTimer.Start()
}

# ---- 0.15초마다: 설정·플레이어 소식이 바뀌었는지, 지금 보일 때인지 ----
$script:lastWrite = [datetime]::MinValue
$script:now = $null
$script:tick = 0
$script:wasAlive = $false
$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(150)
$timer.Add_Tick({
    $script:tick++
    Step-Http
    $redraw = $false
    if (Read-Cfg) {
        if ([double]$script:cfg.quit_at -gt $script:startedAt) { $script:app.Shutdown(); return }  # 설정 창의 '끄기'
        Set-Place; Set-MinHeight; $redraw = $true; $script:ctItem.Checked = [bool]$script:cfg.clickthrough
        $script:vtItem.Checked = [bool]$script:cfg.v_clickthrough; if (-not $Test) { Step-Pip }
    }
    if (-not $Test -and $script:tick % 4 -eq 0) { Step-Pip }   # 0.6 s: a new PiP window gets the 영상 오버레이 too
    if (-not $Test -and $script:pip) { $ph = -not (Test-ShowPip); if ($ph -ne $script:pipHidden) { $script:pipHidden = $ph; Step-Pip } }
    Set-Frame   # the 설정 window stopped saying it's open (closed tab …): the line goes after 8 s
    $ed = Test-Editing
    if ($ed -ne $script:editing) { $script:editing = $ed; $redraw = $true }
    if ($redraw) { Set-ExStyle }
    try {
        $t = [IO.File]::GetLastWriteTimeUtc($script:NowFile)
        if ($t -ne $script:lastWrite) { $script:now = Read-Json $script:NowFile; $script:lastWrite = $t; $redraw = $true }
    } catch {}  # 플레이어가 막 쓰는 중이면 다음에
    $alive = $script:now -and ((Get-Epoch) - [double]$script:now.at) -lt $STALE_MS
    if ($alive -ne $script:wasAlive) { $script:wasAlive = $alive; $redraw = $true }
    if ($redraw) { Show-Now }
    if ($script:tick % 20 -eq 1) {  # 3초마다: 붙일 프로그램이 켜져 있는지 · 프로그램 목록
        $tn = ([string]$script:cfg.target) -replace '\.exe$', ''
        $script:targetRunning = [bool]($tn -and (Get-Process -Name $tn -ErrorAction SilentlyContinue))
        $sk = Get-ScreensKey   # monitors changed (unplugged · resolution): fit the window again
        if ($sk -ne $script:screensKey) { $script:screensKey = $sk; Set-Place }
        if ($script:tick % 40 -eq 1) { Write-Programs }
    }
    $show = $Test -or $script:editing -or ($script:cfg.enabled -and (Test-ShowNow))   # enabled: 화면의 '오버레이 켜기/끄기' 
    $vis = $(if ($show) { 'Visible' } else { 'Hidden' })
    # 창째 숨김 (글자만 숨기면 보이지 않는 창이 그 자리의 마우스 클릭을 막음)
    if ($w.Visibility -ne $vis) { $w.Visibility = $vis; if ($show) { Set-ExStyle } }
    if ($show -and $script:tick % 7 -eq 0) { [OvWin]::KeepOnTop((Get-Hwnd)) }  # 게임이 맨 위를 가져가도 1초마다 다시 위로
})

# ---- 끌어 옮기기 (클릭 통과를 끈 동안 · 설정 창이 열려 있는 동안) ----
$w.Add_MouseLeftButtonDown({
    try { $w.DragMove() } catch {}
    $script:cfg.x = [int]$w.Left; $script:cfg.y = [int]$w.Top; $script:cfg.cx = [int]($w.Left + $w.ActualWidth / 2)
    if ($script:cfg.x -eq -1 -and $script:cfg.y -eq -1) { $script:cfg.x = 0 }   # -1,-1 = the reset marker (Set-Place)
    Update-CfgFile @{ x = $script:cfg.x; y = $script:cfg.y; cx = $script:cfg.cx }
    Set-Place   # dropped on another monitor: fit its width there
})
$w.Add_SourceInitialized({
    Set-ExStyle
    # Ctrl+Alt+P: 영상 오버레이 클릭 통과 on / off (the PiP window can't be clicked to turn it off)
    try {
        [System.Windows.Interop.HwndSource]::FromHwnd((Get-Hwnd)).AddHook([System.Windows.Interop.HwndSourceHook] {
            param($hwnd, $msg, $wp, $lp, [ref]$handled)
            if ($msg -eq 0x312) { Switch-VThrough; $handled.Value = $true }
            [IntPtr]::Zero
        })
        if (-not $Test) { [void][PipWin]::RegisterHotKey((Get-Hwnd), 1, 0x4003, 0x50) }   # MOD_ALT | MOD_CONTROL | MOD_NOREPEAT, P
    } catch {}
})

# ---- 알림 영역 아이콘 (우클릭: 클릭 통과 · 종료 — 다른 설정은 ⚙ 가사 오버레이 설정) ----
$tray = New-Object System.Windows.Forms.NotifyIcon
$tray.Icon = [System.Drawing.SystemIcons]::Information
$tray.Text = '가사 오버레이 (설정: 플레이어 ⚙)'
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$script:ctItem = $menu.Items.Add('클릭 통과')
$script:ctItem.CheckOnClick = $true; $script:ctItem.Checked = [bool]$script:cfg.clickthrough
$script:ctItem.Add_Click({ $script:cfg.clickthrough = $this.Checked; Set-ExStyle; Update-CfgFile @{ clickthrough = $this.Checked } })
$script:vtItem = $menu.Items.Add('영상 오버레이 클릭 통과 (Ctrl+Alt+P)')
$script:vtItem.Checked = [bool]$script:cfg.v_clickthrough
$script:vtItem.Add_Click({ Switch-VThrough })
[void]$menu.Items.Add('-')
$quit = $menu.Items.Add('종료')
$quit.Add_Click({ $script:app.Shutdown() })
$tray.ContextMenuStrip = $menu
$tray.Visible = -not $Test

# ---- 실행 ----
$script:app = New-Object System.Windows.Application
$script:app.ShutdownMode = 'OnExplicitShutdown'
if ($Test) {  # 시험: 몇 초 뒤 그린 글자를 출력하고 끝냄
    $stop = New-Object System.Windows.Threading.DispatcherTimer
    $stop.Interval = [TimeSpan]::FromSeconds($Test)
    $stop.Add_Tick({
        "창: 투명={0} 항상위={1} 불투명도={2} 크기={3}x{4} · 설정: 글자 {5} · 테두리 {6} · 폭 {7} · 클릭 통과 {8} · 설정 중 {9} · 프로그램 '{10}'" -f $w.AllowsTransparency, $w.Topmost,
            $w.Opacity, [int]$w.ActualWidth, [int]$w.ActualHeight, $script:cfg.size, $script:cfg.outline, $script:cfg.width_pct, $script:cfg.clickthrough, $script:editing, $script:cfg.target | Write-Host
        $script:panel.Children | ForEach-Object { "[{0}칸 테두리 {1}] {2}" -f $_.Children.Count, $(($_.Children | ForEach-Object { $_.Children } | Select-Object -First 1).StrokeThickness), $_.Tag } | Write-Host
        $script:app.Shutdown()
    })
    $stop.Start()
}
$w.Show()
$timer.Start()
[void]$script:app.Run()
if (-not $Test) { [PipWin]::RestoreAll() }   # the PiP windows as they were
$tray.Visible = $false; $tray.Dispose()
if ($script:http) { $script:http.Stop() }
if ($created) { $script:mutex.ReleaseMutex() }
