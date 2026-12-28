#!/bin/bash
# update-check.sh [pkg...] - check packages for new upstream versions, all of them by default
# Runs `xbps-src update-check` on this repo's templates, srcpkgs/<pkg>/update overrides
# its defaults (see "Checking for new upstream releases" in the void-packages Manual)
# Requires: a void-packages checkout (XBPS_DISTDIR, defaults to ../void-packages),
# curl and xbps-uhelper

set -eo pipefail

usage() {
  echo "Usage: $(basename "$0") [pkg...]" >&2
  exit 1
}

while getopts h flag; do
  case $flag in
  h | ?) usage ;;
  esac
done

shift $((OPTIND - 1))

repo=$(cd "$(dirname "$0")/.." && pwd)
distdir=${XBPS_DISTDIR:-$repo/../void-packages}
jobs=${UPDATE_CHECK_JOBS:-8}

if [ ! -x "$distdir/xbps-src" ]; then
  echo "update-check: no xbps-src in $distdir, set XBPS_DISTDIR to a void-packages checkout" >&2
  exit 1
fi

# xbps-src only reads templates from the tree it is run from, so run a copy of it
# from a tree made of void-packages' common/ and etc/ and this repo's srcpkgs/
tree=$(mktemp -d)
trap 'rm -rf "$tree"' EXIT
cp "$distdir/xbps-src" "$tree/"
ln -s "$distdir/common" "$distdir/etc" "$repo/srcpkgs" "$tree/"
mkdir "$tree/outdated" "$tree/failed"

if [ $# -eq 0 ]; then
  # subpackages are symlinks to their source package
  mapfile -t pkgs < <(find "$repo/srcpkgs" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort)
  set -- "${pkgs[@]}"
fi

check() {
  local pkg="$1" output newest
  # a preset epoch and revision stop xbps-src from asking git about its tree
  output=$(SOURCE_DATE_EPOCH=0 XBPS_GIT_REVS=0 "$tree/xbps-src" update-check "$pkg" 2>&1) || true

  # every newer version is listed in ascending order, report the newest
  newest=$(grep -- ' -> ' <<<"$output" | tail -n 1) || true
  if [ -n "$newest" ]; then
    newest="${newest//$pkg-/}"
    echo "$pkg $newest" >"$tree/outdated/$pkg"
  elif [ -n "$output" ]; then
    echo "$output" >"$tree/failed/$pkg"
  fi
}

for pkg in "$@"; do
  if [ ! -f "$repo/srcpkgs/$pkg/template" ]; then
    echo "update-check: could not find template: $pkg" >&2
    exit 1
  fi
  check "$pkg" &
  while [ "$(jobs -rp | wc -l)" -ge "$jobs" ]; do
    wait -n
  done
done
wait

# outdated packages go to stdout as "<pkg> <version> -> <newest>", failed checks to stderr
shopt -s nullglob
cat /dev/null "$tree"/outdated/*
cat /dev/null "$tree"/failed/* >&2
