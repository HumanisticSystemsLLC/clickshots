# ClickShots - notes for a coding assistant

Read this before changing anything. The person using this folder is not a programmer: explain in plain words, change as little as possible, and ask before anything that cannot be undone.

## What this is
- `clickshots.ps1` - the whole tool. A Windows PowerShell 5.1 script that compiles the C# inside it (`Add-Type`) and records one screenshot per mouse click.
- `Start-Recording.cmd` - double-click launcher; asks for a name and saves under `recordings\`.
- `Update.cmd` - double-click `git pull --ff-only`.
- `recordings\` - output, ignored by git. Never commit or upload it: the pictures show the user's screen.

## How the script works
- A low-level mouse hook (`WH_MOUSE_LL`) on its own thread takes the picture inside the hook, before the click reaches the application. Work inside the hook is kept short; Windows removes a hook that is too slow.
- A second thread reads the control under the cursor through UI Automation while the cursor rests; a click with no rest time is held up to 100 ms while that thread reads the control.
- A third thread names, marks and saves the pictures and appends to `steps.md`.
- The embedded C# is written to C# 5 (no `$""`, `?.`, `nameof`, `out var`), because that is what `Add-Type` in Windows PowerShell 5.1 compiles. The file is ASCII with CRLF line endings; keep both.

## What has been tested (2026-12-22)
- On Linux under Wine 10 with scripted clicks: capture before the click, file names, outline, `steps.md`, Monitor and Window scope, clean stop.
- Not tested there, so first suspects when something fails on Windows: the PowerShell part of the script (parameters, `Add-Type` references), real UI Automation results, the three hotkeys.
- Seen under Wine only: with a scripted click whose press and release came in the same instant, the release reached the window late. Not known whether Windows does this.

## Known limits (by design of Windows)
- Clicks on a window that runs as administrator are seen only when the script itself runs as administrator.
- The UAC consent screen cannot be captured.
- A program that does not expose its buttons to UI Automation gives a screenshot with a ring at the click point and no button name.

## When the user reports a problem
1. Reproduce it first: run `Start-Recording.cmd` or the script and get the exact error text.
2. Fix only what the error shows. List other suspicions instead of changing them.
3. Changes made here are local. To send a fix back, the user tells the maintainer; do not push unless the user asks and has access.
