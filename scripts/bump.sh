#!/bin/bash
# bump.sh <pkg> [version] - update a template to a new upstream version
# Sets version to the given one, or to the newest one update-check.sh finds, resets
# revision and updates the checksums with gensum.sh. Building and committing is up to you
# Requires: see update-check.sh (unless a version is given) and gensum.sh

set -eo pipefail

usage() {
  echo "Usage: $(basename "$0") <pkg> [version]" >&2
  exit 1
}

while getopts h flag; do
  case $flag in
  h | ?) usage ;;
  esac
done

shift $((OPTIND - 1))

[ $# -eq 0 ] || [ $# -gt 2 ] && usage

scripts=$(cd "$(dirname "$0")" && pwd)
pkg="$1"
new="$2"
template="$scripts/../srcpkgs/$pkg/template"

if [ ! -f "$template" ]; then
  echo "bump: could not find template: $pkg" >&2
  exit 1
fi

old=$(sed -n 's/^version=//p' "$template")

if [ -z "$new" ]; then
  # prints "<pkg> <version> -> <newest>" when the package is outdated
  new=$("$scripts/update-check.sh" "$pkg")
  new="${new##* -> }"
  if [ -z "$new" ]; then
    echo "bump: no newer version found for $pkg-$old" >&2
    exit 1
  fi
fi

sed -i -e "s/^version=.*/version=$new/" -e "s/^revision=.*/revision=1/" "$template"
"$scripts/gensum.sh" -i "$template"

echo "$pkg: update to $new"
