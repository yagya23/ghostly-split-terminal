#!/bin/bash
# Sets up tiled terminals in Ghostty on a Mac, from scratch:
# Cmd+N grid tiling, double-click to maximise, and a close button per pane.
#
#   ./install.sh           install (also installs Ghostty and Hammerspoon if missing)
#   ./install.sh --check   only report what is missing; changes nothing
#
# Needs macOS 13+ and Homebrew. Windows: see the README.
set -euo pipefail

MIN_MACOS=13
MIN_GHOSTTY=1.4

here="$(cd "$(dirname "$0")" && pwd)"
stamp="$(date +%Y%m%d-%H%M%S)"
check_only=false
case "${1:-}" in
  --check) check_only=true ;;
  "") ;;
  *) echo "Usage: $0 [--check]"; exit 2 ;;
esac

ok()   { echo "  ok       $*"; }
miss() { echo "  missing  $*"; missing=$((missing + 1)); }
die()  { echo "Error: $*" >&2; exit 1; }
missing=0

# Prints the path of an installed app, looking in both Applications folders.
app_path() {
  local dir
  for dir in /Applications "$HOME/Applications"; do
    if [ -d "$dir/$1.app" ]; then echo "$dir/$1.app"; return 0; fi
  done
  return 1
}

app_version() { defaults read "$1/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo 0; }

# True if version $1 is at least version $2.
at_least() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" = "$2" ]; }

# --- Prerequisites ---------------------------------------------------------
echo "Checking prerequisites:"

if [ "$(uname -s)" != "Darwin" ]; then
  die "this script is for macOS. On Windows, follow the Windows section of the README."
fi

macos="$(sw_vers -productVersion)"
if at_least "$macos" "$MIN_MACOS"; then
  ok "macOS $macos"
else
  die "macOS $macos is too old; Ghostty and Hammerspoon need macOS $MIN_MACOS or later."
fi

if command -v brew >/dev/null 2>&1; then
  have_brew=true; ok "Homebrew"
else
  have_brew=false; miss "Homebrew (install it from https://brew.sh)"
fi

if ghostty="$(app_path Ghostty)"; then
  gv="$(app_version "$ghostty")"
  if at_least "$gv" "$MIN_GHOSTTY"; then
    ok "Ghostty $gv"
  else
    miss "Ghostty $MIN_GHOSTTY or later (found $gv; update with: brew upgrade --cask ghostty)"
  fi
else
  ghostty=""; miss "Ghostty (will be installed)"
fi

if hammerspoon="$(app_path Hammerspoon)"; then
  ok "Hammerspoon $(app_version "$hammerspoon")"
else
  hammerspoon=""; miss "Hammerspoon (will be installed)"
fi

if $check_only; then
  echo
  if [ "$missing" -eq 0 ]; then echo "Everything needed is installed."; else echo "$missing item(s) missing."; fi
  exit 0
fi

# --- Install the apps ------------------------------------------------------
# Without admin rights /Applications is read-only; use ~/Applications then.
cask_args=()
if [ ! -w /Applications ]; then
  mkdir -p "$HOME/Applications"
  cask_args=(--appdir="$HOME/Applications")
fi

if [ -z "$ghostty" ] || [ -z "$hammerspoon" ]; then
  $have_brew || die "Homebrew is needed to install the missing apps. Install it from https://brew.sh and run this again."
fi

if [ -z "$ghostty" ]; then
  echo "Installing Ghostty..."
  brew install --cask ${cask_args[@]+"${cask_args[@]}"} ghostty
  ghostty="$(app_path Ghostty)" || die "Ghostty did not install."
fi
gv="$(app_version "$ghostty")"
at_least "$gv" "$MIN_GHOSTTY" || die "Ghostty $gv is too old; $MIN_GHOSTTY or later is needed. Run: brew upgrade --cask ghostty"

if [ -z "$hammerspoon" ]; then
  echo "Installing Hammerspoon..."
  brew install --cask ${cask_args[@]+"${cask_args[@]}"} hammerspoon
  app_path Hammerspoon >/dev/null || die "Hammerspoon did not install."
fi

# --- Copy the config files -------------------------------------------------
echo "Installing config files:"
replaced=false
look_dir="$HOME/Library/Application Support/com.mitchellh.ghostty"
mkdir -p "$HOME/.config/ghostty" "$HOME/.hammerspoon" "$look_dir"
for pair in "ghostty-config:$HOME/.config/ghostty/config" "ghostty-look-config:$look_dir/config.ghostty" "hammerspoon-init.lua:$HOME/.hammerspoon/init.lua"; do
  src="$here/${pair%%:*}"; dst="${pair#*:}"
  [ -f "$src" ] || die "$src is missing; run this script from the repo folder."
  if [ -e "$dst" ] && cmp -s "$src" "$dst"; then
    echo "  unchanged  $dst"
    continue
  fi
  if [ -e "$dst" ]; then
    cp "$dst" "$dst.bak-$stamp"
    echo "  backed up  $dst -> $dst.bak-$stamp"
    replaced=true
  fi
  cp "$src" "$dst"
  echo "  installed  $dst"
done

open -a Hammerspoon

cat <<'MSG'

Done. Three manual steps remain (macOS will not let a script do them):
  1. System Settings > Privacy & Security > Accessibility: switch Hammerspoon on.
     If macOS offers a full or a per-app choice, pick the full one.
  2. Open Ghostty and press Cmd+Shift+, to reload its config (or quit and reopen it).
  3. Press Cmd+N in Ghostty and allow the "Hammerspoon wants to control Ghostty" prompt.
MSG

if $replaced; then
  echo
  echo "Your previous config was replaced; the old file is the .bak-$stamp copy"
  echo "next to it, so merge back anything you still need."
fi
