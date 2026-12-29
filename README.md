# Ghostty split-terminal setup

Tiled terminals in Ghostty (macOS, Ghostty 1.4+).

![Sixteen Ghostty terminals tiled in a 4x4 grid](docs/screenshot.png)

| Action | Result |
|---|---|
| Cmd+N | New terminal as a tile: 2 = left/right, 3 = one left + two stacked right, 4 = 2x2, then keeps halving the biggest pane |
| Double-click a pane | Maximise it; double-click again to restore |
| Cmd+Shift+Enter | Maximise / restore from the keyboard |
| Cmd+Shift+N | A real separate window |
| Cmd+W | Close the focused pane |
| Option + double-click | Ghostty's normal double-click (select word) |

## Files

- `ghostty-config` -> `~/.config/ghostty/config`
- `hammerspoon-init.lua` -> `~/.hammerspoon/init.lua` (Cmd+N grid and double-click; Ghostty has no mouse bindings)
- `install.sh` — installs Hammerspoon if missing, backs up existing files, copies both into place

## Install on another Mac

1. Install Ghostty and Homebrew.
2. Run `./install.sh`.
3. System Settings > Privacy & Security: give Hammerspoon the full
   Accessibility / "System & App Protection Override" permission (the per-app option is not enough).
4. Allow the "Hammerspoon wants to control Ghostty" prompt on the first Cmd+N.
5. Press Cmd+Shift+, in Ghostty to reload its config.

## Notes

- The grid assumes panes were opened with Cmd+N; closing a pane does not rearrange the rest.
- If Hammerspoon is not running, Cmd+N falls back to Ghostty's own automatic split.
- These files are copies. After changing the live config, copy it back here.
