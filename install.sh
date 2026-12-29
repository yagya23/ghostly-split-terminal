#!/bin/bash
# Installs the Ghostty tiling setup on a Mac: Cmd+N grid tiling and
# double-click to maximise/restore a pane. Needs Ghostty 1.4+ and Homebrew.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
stamp="$(date +%Y%m%d-%H%M%S)"

if ! ls /Applications/Ghostty.app "$HOME/Applications/Ghostty.app" >/dev/null 2>&1; then
  echo "Ghostty is not installed. Install it first: brew install --cask ghostty"; exit 1
fi

if ! ls /Applications/Hammerspoon.app "$HOME/Applications/Hammerspoon.app" >/dev/null 2>&1; then
  mkdir -p "$HOME/Applications"
  brew install --cask --appdir="$HOME/Applications" hammerspoon
fi

mkdir -p "$HOME/.config/ghostty" "$HOME/.hammerspoon"
for pair in "ghostty-config:$HOME/.config/ghostty/config" "hammerspoon-init.lua:$HOME/.hammerspoon/init.lua"; do
  src="$here/${pair%%:*}"; dst="${pair#*:}"
  if [ -e "$dst" ]; then cp "$dst" "$dst.bak-$stamp"; echo "Backed up $dst"; fi
  cp "$src" "$dst"; echo "Installed $dst"
done

open -a Hammerspoon
cat <<'MSG'

Done. Two manual steps remain (macOS will not let a script do them):
  1. System Settings > Privacy & Security: give Hammerspoon the
     Accessibility / "System & App Protection Override" permission (full, not per-app).
  2. Allow the "Hammerspoon wants to control Ghostty" prompt on first Cmd+N.
Then press Cmd+Shift+, in Ghostty to reload its config.
MSG
