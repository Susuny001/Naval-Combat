#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
scratch=$(mktemp -d)
p=""
cleanup() {
  if [[ -n "$p" ]]; then
    kill "$p" 2>/dev/null || true
    wait "$p" 2>/dev/null || true
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT
export HOME="$scratch/home" XDG_DATA_HOME="$scratch/data" XDG_CONFIG_HOME="$scratch/config" XDG_CACHE_HOME="$scratch/cache"
export GODOT_SILENCE_ROOT_WARNING=1
unset NAVAL_DATABASE_URL
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
godot=$(command -v "${GODOT_BIN:-godot}")
if [[ $(head -c 2 "$godot") == '#!' ]]; then
  printf 'GODOT_BIN must point to a native executable, not a profile-changing wrapper.\n' >&2
  exit 1
fi
# A native Godot executable is required; wrappers that override HOME/XDG are unsafe for this test.
HOST=127.0.0.1 PORT=37123 DATA_DIR="$scratch/server" PUBLIC_ORIGIN="" node server/index.js > "$scratch/server.log" 2>&1 &
p=$!
for ((i=0; i<100; i++)); do
  if ! kill -0 "$p" 2>/dev/null; then cat "$scratch/server.log" >&2; exit 1; fi
  if grep -q 'listening on 37123' "$scratch/server.log"; then break; fi
  sleep .05
done
grep -q 'listening on 37123' "$scratch/server.log"
mkdir "$scratch/game"
tar --exclude='./.godot' -C game -cf - . | tar -C "$scratch/game" -xf -
cp tests/net.gd "$scratch/net.gd"
timeout 60 "$godot" --headless --path "$scratch/game" --import > "$scratch/import.log" 2>&1 || { cat "$scratch/import.log" >&2; exit 1; }
TIDE_LOCAL=1 timeout 35 "$godot" --headless --path "$scratch/game" --script ../net.gd "$@"
