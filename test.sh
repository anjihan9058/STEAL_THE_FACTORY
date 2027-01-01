#!/usr/bin/env sh
# Types, lint, format, all tests and both place files. Takes about half a minute.
cd "$(dirname "$0")" && exec lune run tools/build/check "$@"
