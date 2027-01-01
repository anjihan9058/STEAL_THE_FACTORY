#!/usr/bin/env sh
# Builds StealTheFactory.rbxlx only. Use test.sh for the full check.
set -e
cd "$(dirname "$0")"
rojo build default.project.json -o StealTheFactory.rbxlx
