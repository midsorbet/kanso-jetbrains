#!/usr/bin/env bash
# Refresh intellij/<build>/ for another IDE build.
#
#   scripts/update-intellij.sh <build> <IDE home> [Scala plugin zip]
#
# <build> is the IDE build number, for example 263.8311.190 (Help > About).
# <IDE home> is the installed IDE of that build (on macOS: "IntelliJ IDEA.app/Contents").
# Then set BUILD in src/kanso_jetbrains/intellij.py and run the tests.
set -euo pipefail
build=$1
home=$2
build_file="$home/build.txt"
[[ -f "$build_file" ]] || build_file="$home/Resources/build.txt"
actual=$(<"$build_file")
if [[ ${actual#*-} != "$build" ]]; then
  echo "Expected build $build, found $actual in $home" >&2
  exit 1
fi

out="intellij/$build"
mkdir -p "$out"
# Take the parent chain from the same distribution as the editor schemes.
unzip -joq "$home/lib/intellij.platform.resources.jar" \
  themes/islands/ManyIslands{Dark,Light}.theme.json \
  themes/expUI/expUI_{dark,light,light_with_light_header}.theme.json \
  themes/{intellijlaf,darcula}.theme.json -d "$out"
python3 scripts/extract-ide-schemes.py "$home" "$out"

# Use a locked Marketplace archive when supplied, or ask for a compatible release.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
scala=${3:-}
if [[ -z "$scala" ]]; then
  scala="$work/scala.zip"
  curl -fsSL "https://plugins.jetbrains.com/pluginManager?action=download&id=org.intellij.scala&build=IU-$build" -o "$scala"
fi
unzip -q "$scala" -d "$work"
python3 scripts/extract-scala-plugin.py "$work/Scala" "$out"
