#!/bin/sh
# Run every tests/test_*.lua with the Lua 5.0 interpreter; non-zero exit on failure.
LUA=${LUA:-/home/claude/octo/tools/lua50/lua50}
cd "$(dirname "$0")/.." || exit 1
status=0
for f in tests/test_*.lua; do
  "$LUA" -e "dofile('tests/harness.lua'); dofile('tests/mock.lua'); T.file='$(basename "$f")'" "$f" || status=1
done
if [ $status -ne 0 ]; then echo "TESTS FAILED"; else echo "ALL TESTS PASSED"; fi
exit $status
