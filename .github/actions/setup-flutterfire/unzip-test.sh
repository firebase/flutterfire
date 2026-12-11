#!/bin/bash
# Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
# for details. All rights reserved. Use of this source code is governed by a
# BSD-style license that can be found in the LICENSE file.

set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
unzip_cmd="$root/unzip"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

fail() {
  echo "unzip-test: $*" >&2
  exit 1
}

expect_reject() {
  set +e
  "$unzip_cmd" "$@" >/dev/null 2>"$work/err"
  status=$?
  set -e
  if [ "$status" -ne 2 ]; then
    fail "expected exit 2 for [$*], got $status"
  fi
}

expect_reject
expect_reject -q only
expect_reject -q -o "$work/missing.zip" -x "$work/out"

cat > "$work/fake-tar" << 'EOF'
#!/bin/bash
set -euo pipefail
if [ "$1" != "-xf" ] || [ "$3" != "-C" ] || [ "$#" -ne 4 ]; then
  echo "fake-tar: unexpected args: $*" >&2
  exit 3
fi
unzip -q -o "$2" -d "$4"
EOF
chmod +x "$work/fake-tar"

mkdir -p "$work/src/flutter"
printf 'hi' > "$work/src/flutter/hello.txt"
printf 'ok' > "$work/src/flutter/spaced name.txt"
(cd "$work/src" && zip -q -r "$work/sample.zip" flutter)

mkdir -p "$work/out"
UNZIP_STANDIN_TAR="$work/fake-tar" \
  "$unzip_cmd" -q -o "$work/sample.zip" -d "$work/out"

[ "$(cat "$work/out/flutter/hello.txt")" = "hi" ] || fail "hello.txt mismatch"
[ "$(cat "$work/out/flutter/spaced name.txt")" = "ok" ] || fail "spaced name mismatch"

printf 'old\n' > "$work/out/flutter/hello.txt"
UNZIP_STANDIN_TAR="$work/fake-tar" \
  "$unzip_cmd" -q -o "$work/sample.zip" -d "$work/out"
[ "$(cat "$work/out/flutter/hello.txt")" = "hi" ] || fail "overwrite failed"

echo "unzip stand-in ok"
