# Ghostty split-terminal setup

Tiled terminals in one window: every new terminal opens as a tile, and the tiles stay in a grid.

![Sixteen Ghostty terminals tiled in a 4x4 grid](docs/screenshot.png)

- **macOS** — the full setup, with Ghostty and Hammerspoon. One script installs it.
- **Windows** — Ghostty has no official Windows release, so the same idea is set up in Windows Terminal. It is a close match, not an identical one; see [what differs](#what-differs-from-the-mac-setup).

## macOS

### What you get

| Action | Result |
|---|---|
| Cmd+N | New terminal as a tile: 2 = left/right, 3 = one left + two stacked right, 4 = 2x2, then keeps halving the biggest pane |
| Double-click a pane | Maximise it; double-click again to restore |
| Cmd+Shift+Enter | Maximise / restore from the keyboard |
| Cmd+Shift+N | A real separate window |
| Cmd+W | Close the focused pane |
| Option + double-click | Ghostty's normal double-click (select word) |

### Prerequisites

| Needed | Why | How to get it |
|---|---|---|
| macOS 13 or later | Minimum for Ghostty and Hammerspoon | Apple menu > About This Mac shows your version |
| [Homebrew](https://brew.sh) | Installs the two apps | See step 1 below |
| git | Downloads this repo | Comes with Apple's command line tools; macOS offers to install them the first time you run `git` |
| [Ghostty](https://ghostty.org) 1.4 or later | The terminal; 1.4 is needed for the scripted splits | `install.sh` installs it |
| [Hammerspoon](https://www.hammerspoon.org) | Handles Cmd+N tiling and double-click, which Ghostty cannot do alone | `install.sh` installs it |

You do not need admin rights: without them the apps go into `~/Applications`.

### Install from scratch

1. Install Homebrew, if `brew --version` prints nothing. Paste this into Terminal:

   ```sh
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   ```

   When it finishes it prints two "Next steps" commands; run those too, then open a new Terminal window.

2. Download this repo and run the installer:

   ```sh
   git clone https://github.com/yagya23/ghostly-split-terminal.git
   cd ghostly-split-terminal
   ./install.sh
   ```

   The script checks the prerequisites, installs Ghostty and Hammerspoon if they are missing, and copies the two config files into place. To see what is missing without changing anything, run `./install.sh --check`.

3. Give Hammerspoon permission. Open System Settings > Privacy & Security > Accessibility and switch Hammerspoon on. If macOS offers a full or a per-app choice, pick the full one; the per-app option is not enough.

4. Open Ghostty and press Cmd+Shift+, to reload its config (or quit and reopen it).

5. Press Cmd+N. macOS asks once whether Hammerspoon may control Ghostty; allow it.

Cmd+N now adds tiles, and double-clicking a tile maximises it.

### If you already use Ghostty or Hammerspoon

`install.sh` replaces `~/.config/ghostty/config` and `~/.hammerspoon/init.lua`. It first saves the old file next to it as `.bak-<date>-<time>`, so copy back any settings of your own that you still need. Running the script again is safe: files that are already up to date are left alone.

### Uninstall

Restore the `.bak-*` files (or delete the two config files), then quit Hammerspoon. To remove the apps as well: `brew uninstall --cask hammerspoon ghostty`.

## Windows

Ghostty's own site lists Windows as planned, not released, and Hammerspoon is Mac-only. The steps below set up the same layout in Windows Terminal instead. They follow Windows Terminal's documented settings but have not been tested on a Windows machine.

### What you get

| Action | Result |
|---|---|
| Ctrl+Alt+N | New terminal as a tile, splitting the focused pane along its longer side |
| Ctrl+Shift+Enter | Maximise / restore the focused pane |
| Ctrl+Shift+N | A real separate window |
| Ctrl+Shift+W | Close the focused pane |
| Alt+Arrow keys | Move between panes |

### Prerequisites

| Needed | Why | How to get it |
|---|---|---|
| Windows 10 (version 19041 or later) or Windows 11 | Minimum for Windows Terminal | Settings > System > About shows your version |
| [Windows Terminal](https://aka.ms/terminal) | The terminal | Already installed on Windows 11. On Windows 10, install it from the Microsoft Store, or run `winget install Microsoft.WindowsTerminal` in PowerShell |

### Set up from scratch

1. Open Windows Terminal and press Ctrl+, to open Settings.
2. Under Startup, set "Launch mode" to Maximized, so the tiles divide the whole screen.
3. Click "Open JSON file" at the bottom left.
4. Find the `"actions"` list and add the four entries from [`windows-terminal-actions.json`](windows-terminal-actions.json) inside its square brackets, with a comma between entries.
5. Save the file. Windows Terminal applies it straight away.

Press Ctrl+Alt+N a few times to build the grid.

### What differs from the Mac setup

- **The grid is not automatic.** A new tile splits the pane you are in, not the biggest pane. To keep an even grid, click the largest pane before pressing Ctrl+Alt+N.
- **No double-click to maximise.** Windows Terminal has no mouse binding for it; use Ctrl+Shift+Enter.
- **Community Ghostty ports exist**, but they are unofficial forks and this repo does not cover them.

## Files

- `install.sh` — macOS installer: checks prerequisites, installs missing apps, backs up and copies the config files
- `ghostty-config` -> `~/.config/ghostty/config`
- `hammerspoon-init.lua` -> `~/.hammerspoon/init.lua` (Cmd+N grid and double-click; Ghostty has no mouse bindings)
- `windows-terminal-actions.json` — key bindings to paste into Windows Terminal's settings

## Notes

- The Mac grid assumes panes were opened with Cmd+N; closing a pane does not rearrange the rest.
- If Hammerspoon is not running, Cmd+N falls back to Ghostty's own automatic split.
- Ghostty on macOS also reads `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty`. If that file exists and sets the same keys, its values win.
- These files are copies. After changing the live config, copy it back here.
