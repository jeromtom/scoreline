#!/bin/sh
# Symlink worldcup.sh into ~/.local/bin as `worldcup`.
set -e

here=$(cd "$(dirname "$0")" && pwd)
bin_dir="$HOME/.local/bin"

mkdir -p "$bin_dir"
chmod +x "$here/worldcup.sh"
ln -sf "$here/worldcup.sh" "$bin_dir/worldcup"

echo "Installed: $bin_dir/worldcup -> $here/worldcup.sh"

case ":$PATH:" in
  *":$bin_dir:"*) ;;
  *) echo "Note: $bin_dir is not on your PATH. Add this to your shell profile:"
     echo "  export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac

if ! command -v jq >/dev/null 2>&1; then
  echo "Note: jq is required. Install it with: brew install jq"
fi

echo
echo "Try it:            worldcup"
echo "Statusline mode:   worldcup statusline"
echo "See README.md for Claude Code statusline integration."
