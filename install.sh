#!/bin/sh
# Symlink scoreline.sh into ~/.local/bin as `scoreline`.
set -e

here=$(cd "$(dirname "$0")" && pwd)
bin_dir="$HOME/.local/bin"

mkdir -p "$bin_dir"
chmod +x "$here/scoreline.sh"
ln -sf "$here/scoreline.sh" "$bin_dir/scoreline"

# Clean up the pre-rename command name if it points at this project
if [ -L "$bin_dir/worldcup" ]; then
  case "$(readlink "$bin_dir/worldcup")" in
    *worldcup.sh|"$here"/*) rm -f "$bin_dir/worldcup" ;;
  esac
fi

echo "Installed: $bin_dir/scoreline -> $here/scoreline.sh"

case ":$PATH:" in
  *":$bin_dir:"*) ;;
  *) echo "Note: $bin_dir is not on your PATH. Add this to your shell profile:"
     echo "  export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac

if ! command -v jq >/dev/null 2>&1; then
  echo "Note: jq is required. Install it with: brew install jq"
fi

echo
echo "Try it:            scoreline"
echo "Statusline mode:   scoreline statusline"
echo "See README.md for Claude Code statusline integration."
