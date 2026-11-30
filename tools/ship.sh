#!/bin/bash
# Copy this repo's add-ons into the forever-addons repo (what Alejandro's computers pull), the same way every time.
#   tools/ship.sh [path to forever-addons]      (default: ../forever-addons)
# Runs the checks first, copies Untamed (core) into Untamed/ and each Untamed_* module to the top level, removes
# files that are gone here, stamps the newest CHANGELOG version into every TOC, then proves the copy: every shipped
# file equals its source and every file a TOC lists is there. It does not commit or push.
#
# Why a script: from 2.50 to 2.55 the copy was typed by hand with a filter that also skipped Untamed_Forever.toc,
# so the shipped TOC went stale and files added in those versions (the roll window, the profession recorder, the new
# beasts, the flight point recorder) were shipped but never loaded.
set -euo pipefail
cd "$(dirname "$0")/.."
DEST="${1:-../forever-addons}"
[ -d "$DEST/.git" ] || { echo "no forever-addons repo at $DEST"; exit 1; }
VERSION=$(grep -m1 '^## v' CHANGELOG.md | sed 's/^## v//')
[ -n "$VERSION" ] || { echo "no version in CHANGELOG.md"; exit 1; }
MODULES=$(ls -d Untamed_*/ | tr -d /)

echo "== checks"
python3 tests/run.py | grep -c PASS | grep -qx 7 || { echo "tests/run.py: not 7 PASS"; exit 1; }
python3 tools/check_globals.py
python3 tests/prof_plan.py | tail -1 | grep -qx PASS || { echo "tests/prof_plan.py failed"; exit 1; }
python3 tools/extract_strings.py >/dev/null
git diff --quiet -- tools/phrases_enUS.lua || echo "note: tools/phrases_enUS.lua changed, commit it"

echo "== copy (v$VERSION)"
# core: every tracked file except tests, tools, dotfiles, the readme and the module folders
git ls-files | grep -v -e '^tests/' -e '^tools/' -e '^\.' -e '^README' -e '^Untamed_[A-Za-z]*/' > /tmp/ship_core.txt
mkdir -p "$DEST/Untamed"
# (removed here -> removed there)
( cd "$DEST/Untamed" && find . -type f | sed 's|^\./||' ) | while read -r f; do
  grep -qxF "$f" /tmp/ship_core.txt || { rm -f "$DEST/Untamed/$f"; echo "  removed Untamed/$f"; }
done
while read -r f; do
  mkdir -p "$DEST/Untamed/$(dirname "$f")"
  cmp -s "$f" "$DEST/Untamed/$f" || cp "$f" "$DEST/Untamed/$f"
done < /tmp/ship_core.txt
for m in $MODULES; do
  rm -rf "$DEST/$m"
  mkdir -p "$DEST/$m"
  git ls-files "$m" | grep -v '/Files.txt$' | while read -r f; do
    mkdir -p "$DEST/$(dirname "$f")"
    cp "$f" "$DEST/$f"
  done
done
sed -i "s/@project-version@/$VERSION/" "$DEST/Untamed/Untamed_Forever.toc" $(for m in $MODULES; do echo "$DEST/$m/$m.toc"; done)

echo "== verify"
bad=0
while read -r f; do
  if [ "$f" = "Untamed_Forever.toc" ]; then
    diff -q <(sed "s/@project-version@/$VERSION/" "$f") "$DEST/Untamed/$f" >/dev/null || { echo "  DIFFERS: Untamed/$f"; bad=1; }
  else
    cmp -s "$f" "$DEST/Untamed/$f" || { echo "  DIFFERS: Untamed/$f"; bad=1; }
  fi
done < /tmp/ship_core.txt
check_toc() {   # every file the TOC lists exists, and it carries this version
  local dir="$1" toc="$2"
  grep -q "^## Version: $VERSION\$" "$toc" || { echo "  WRONG VERSION: $toc"; bad=1; }
  grep -v -e '^#' -e '^[[:space:]]*$' "$toc" | tr -d '\r' | while read -r line; do
    [ -f "$dir/$(echo "$line" | tr '\\' '/')" ] || { echo "  MISSING: $toc lists $line"; exit 1; }
  done || bad=1
}
check_toc "$DEST/Untamed" "$DEST/Untamed/Untamed_Forever.toc"
for m in $MODULES; do check_toc "$DEST/$m" "$DEST/$m/$m.toc"; done
# every Lua file in core is in the TOC (a file nothing loads is a mistake)
( cd "$DEST/Untamed" && find . -name '*.lua' | sed 's|^\./||' ) | while read -r f; do
  grep -qxF "$(echo "$f" | tr '/' '\\')" <(tr -d '\r' < "$DEST/Untamed/Untamed_Forever.toc") || echo "  note: Untamed/$f is not in the TOC"
done
[ "$bad" = 0 ] || { echo "FAIL"; exit 1; }
echo "PASS: v$VERSION is in $DEST (not committed)"
