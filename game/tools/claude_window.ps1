# Moves the Claude app's window for the pose tool (PoseTool._show_chat; the user's call, 2026-10-16: "have this app
# come and take up some percentage of the screen, maybe the bottom right").
#   show: keeps where the window was (in $Keep), then puts it at x, y, w, h (screen pixels), on top, without taking the
#         keyboard from the game.
#   hide: puts it back where it was (maximized again if it was), behind the game.
#   serve: stays running, reading lines from the game ("show X Y W H" or "hide"), each done at once (the user's ask,
#          2026-10-16: "when I press P I want the claude window to open instantly": starting PowerShell for each press
#          took about 0.75 s); it ends when the game does (its input closes).
param(
	[ValidateSet("show", "hide", "serve")][string]$Mode = "show",
	[int]$X = 0, [int]$Y = 0, [int]$W = 800, [int]$H = 600,
	[string]$Keep = "$env:TEMP\claude_window_place.txt"
)
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class ClaudeWin {
	[StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
	[StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
	[StructLayout(LayoutKind.Sequential)] public struct PLACEMENT {
		public int length, flags, showCmd; public POINT minPos, maxPos; public RECT normal; }
	[DllImport("user32.dll")] public static extern bool GetWindowPlacement(IntPtr h, ref PLACEMENT p);
	[DllImport("user32.dll")] public static extern bool SetWindowPlacement(IntPtr h, ref PLACEMENT p);
	[DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr value);
	[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
	[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
	[DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
	[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
	[DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
	[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
}
"@
# (screen pixels as the game counts them: without this, Windows scales a script's numbers on a high-DPI screen)
[ClaudeWin]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null
$TOPMOST = [IntPtr](-1)
$NOTOPMOST = [IntPtr](-2)
$BOTTOM = [IntPtr]1
$NOSIZE = 0x0001
$NOMOVE = 0x0002
$NOACTIVATE = 0x0010
$SHOWWINDOW = 0x0040
$script:found = [IntPtr]::Zero

# The Claude app's main window (looked up once, again only if it closed).
function Find-Claude {
	if ($script:found -ne [IntPtr]::Zero -and [ClaudeWin]::IsWindow($script:found)) { return $script:found }
	$app = Get-Process -Name "claude" -ErrorAction SilentlyContinue |
		Where-Object { $_.MainWindowHandle -ne 0 -and $_.Path -like "*\app\Claude.exe" } | Select-Object -First 1
	$script:found = if ($app) { $app.MainWindowHandle } else { [IntPtr]::Zero }
	return $script:found
}

function Show-Claude([int]$X, [int]$Y, [int]$W, [int]$H) {
	$win = Find-Claude
	if ($win -eq [IntPtr]::Zero) { return }
	# (kept once: shown again before a hide, it is already in the corner, and the corner is not where it was)
	if (-not (Test-Path $Keep) -and -not [ClaudeWin]::IsIconic($win)) {
		$r = New-Object ClaudeWin+RECT
		[ClaudeWin]::GetWindowRect($win, [ref]$r) | Out-Null
		$zoomed = if ([ClaudeWin]::IsZoomed($win)) { 1 } else { 0 }
		Set-Content -Path $Keep -Value "$($r.Left) $($r.Top) $($r.Right - $r.Left) $($r.Bottom - $r.Top) $zoomed"
	}
	# out of maximized or minimized into a normal window, without taking the keyboard (SW_SHOWNOACTIVATE), then placed
	$p = New-Object ClaudeWin+PLACEMENT
	$p.length = [Runtime.InteropServices.Marshal]::SizeOf($p)
	[ClaudeWin]::GetWindowPlacement($win, [ref]$p) | Out-Null
	$p.showCmd = 4
	[ClaudeWin]::SetWindowPlacement($win, [ref]$p) | Out-Null
	[ClaudeWin]::SetWindowPos($win, $TOPMOST, $X, $Y, $W, $H, $NOACTIVATE -bor $SHOWWINDOW) | Out-Null
}

function Hide-Claude {
	$win = Find-Claude
	if ($win -eq [IntPtr]::Zero) { return }
	[ClaudeWin]::SetWindowPos($win, $NOTOPMOST, 0, 0, 0, 0, $NOSIZE -bor $NOMOVE -bor $NOACTIVATE) | Out-Null
	if (Test-Path $Keep) {
		$v = (Get-Content -Path $Keep -Raw).Trim().Split(" ") | ForEach-Object { [int]$_ }
		[ClaudeWin]::SetWindowPos($win, $NOTOPMOST, $v[0], $v[1], $v[2], $v[3], $NOACTIVATE) | Out-Null
		if ($v[4] -eq 1) { [ClaudeWin]::ShowWindow($win, 3) | Out-Null }  # (SW_MAXIMIZE: as it was)
		Remove-Item -Path $Keep
	}
	[ClaudeWin]::SetWindowPos($win, $BOTTOM, 0, 0, 0, 0, $NOSIZE -bor $NOMOVE -bor $NOACTIVATE) | Out-Null  # (behind the game)
}

if ($Mode -eq "serve") {
	Find-Claude | Out-Null  # (looked up now, so the first P is quick too)
	while ($null -ne ($line = [Console]::In.ReadLine())) {
		$a = $line.Trim().Split(" ")
		if ($a[0] -eq "show" -and $a.Length -ge 5) { Show-Claude ([int]$a[1]) ([int]$a[2]) ([int]$a[3]) ([int]$a[4]) }
		elseif ($a[0] -eq "hide") { Hide-Claude }
	}
	exit 0
}
if ($Mode -eq "show") { Show-Claude $X $Y $W $H } else { Hide-Claude }
exit 0
