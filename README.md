# ClickShots

Takes a screenshot every time you click the mouse, and names each picture after the button you clicked. Use it to turn anything you do on a Windows computer into a step-by-step guide: installing a program, changing a setting, filling in a form, showing a colleague a tech tip.

You need a Windows 10 or 11 computer. Setup takes about 10 minutes and is done once.

---

## Setup (once)

### Step 1 - Install Claude Code

1. Press the **Windows key**, type `powershell`, and click **Windows PowerShell**. (Not the one that ends in "(x86)".)
2. Copy the line below, click in the blue window, right-click to paste, and press **Enter**:

   ```
   irm https://claude.ai/install.ps1 | iex
   ```

3. Wait until it says it is finished. Then **close the window** and open Windows PowerShell again, the same way.

### Step 2 - Sign in with your company Claude account

1. In the new PowerShell window type `claude` and press **Enter**.
2. It asks how you want to sign in. Choose the **Claude account / subscription** choice (the one that mentions Team or Enterprise), not "Console" or "API".
3. Your web browser opens. Sign in with your **work email**, the same way you sign in to claude.ai at work, and approve.
4. Go back to the PowerShell window. It says **Login successful**.

If it asks whether you trust the folder, choose **Yes**.

If you see *"Claude Code access has not been granted for this account"*, your company's Claude administrator has to switch Claude Code on for you. Send them that sentence.

### Step 3 - Let Claude install ClickShots

Copy everything in the box below, paste it into Claude, and press **Enter**:

```
Please set up ClickShots for me. I am not technical, so do each step yourself and tell me in plain words what happened.
1. Check whether Git is installed (git --version). If it is not, install Git for Windows with: winget install --id Git.Git -e --source winget   (if winget is missing, tell me to download it from https://git-scm.com/downloads/win and wait for me).
2. Download ClickShots into my Documents folder: git clone https://github.com/HumanisticSystemsLLC/clickshots.git "$HOME\Documents\clickshots"   (if Git was just installed and the command is not found, use the full path "C:\Program Files\Git\cmd\git.exe").
3. Put a shortcut to Documents\clickshots\Start-Recording.cmd on my Desktop, named "ClickShots - Start Recording".
4. Read Documents\clickshots\MEMORY.md, then tell me how to start my first recording.
```

Claude will ask permission before each command. Choose **Yes** each time. If Windows shows a "Do you want to allow this app to make changes" box while Git installs, choose **Yes**.

When Claude says it is done, you can close the window.

---

## Recording

1. Double-click **ClickShots - Start Recording** on your Desktop (or `Start-Recording.cmd` in `Documents\clickshots`).
2. Type a short name, for example `email-signature` or `install-zoom`, and press **Enter**.
3. Do the thing you want to document. Every click saves a picture.
4. To stop, press **Ctrl + Shift + F12**. The folder with your pictures opens.

While recording:

| Keys | What it does |
| --- | --- |
| Ctrl + Shift + F9 | Take a picture now, without clicking (for a progress bar or a final screen) |
| Ctrl + Shift + F10 | Pause, and press again to continue |
| Ctrl + Shift + F12 | Stop |

Each recording gets its own folder, so you can make as many guides as you like. What you get, in `Documents\clickshots\recordings\<name>_<date>_<time>`:

- Numbered pictures, for example `003_143212_click_Save-button_Signatures-and-Stationery.png`, with a red box around the button you clicked.
- A `raw` folder with the same pictures without the red box.
- `steps.md`, a list of the steps in order ("Step 3 - Click "Save" (button) in "Signatures and Stationery"").

Good to know:

- The pictures show your **whole screen**. Close email, chats and anything private before you start.
- The Windows box that dims the screen and asks "Do you want to allow this app to make changes" cannot be photographed by any program. Take a phone photo of it if you need it.
- If clicks inside an installer are not recorded, the installer is running as administrator. Right-click `Start-Recording.cmd` and choose **Run as administrator**, then record again.
- Some programs do not tell Windows what their buttons are called. You still get every picture, with a red circle where you clicked instead of a box and a name.

---

## Getting the newest version

Double-click `Update.cmd` in `Documents\clickshots`. It says "ClickShots is up to date" when done.

Claude Code updates itself.

---

## If something goes wrong

1. Open Windows PowerShell and type these two lines, pressing **Enter** after each:

   ```
   cd $HOME\Documents\clickshots
   claude
   ```

2. Tell Claude what happened in your own words, and paste any red error text. For example:

   ```
   Read MEMORY.md first. When I double-click Start-Recording.cmd I get this error: <paste the error here>
   ```

3. If Claude fixes it, tell the person who gave you ClickShots what the fix was, so everyone gets it.

If Claude itself will not start, type `claude doctor` in PowerShell and send the result to the person who gave you ClickShots.

---

## For the maintainer

- `clickshots.ps1` is the whole tool; `MEMORY.md` describes how it works, what was tested and the known limits.
- Run it directly for more options: `powershell -ExecutionPolicy Bypass -File .\clickshots.ps1 -Name demo -Scope Window` (`Get-Help .\clickshots.ps1 -Full` lists them).
- `recordings\` is ignored by git.
