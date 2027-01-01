#!/usr/bin/env sh
# Strict type check against the Roblox API definitions. Needs rojo and luau-lsp on PATH.
set -e
cd "$(dirname "$0")/../.."
mkdir -p .cache
DEFS=.cache/globalTypes.d.luau
[ -f "$DEFS" ] || curl -sfL https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.71.0/scripts/globalTypes.d.luau -o "$DEFS"
rojo sourcemap default.project.json -o sourcemap.json >/dev/null
luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --definitions=@roblox="$DEFS" --base-luaurc=.luaurc src
echo "typecheck ok"
