#!/bin/bash
# release-url.sh <pkg> [version] - print a link to the release notes of a package version
# In order of preference: a changelog with the version in its URL, the release page of
# the forge that distfiles come from, any other changelog, homepage
# Does not require xbps-src or void-packages, does not check that the link works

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

template="$(dirname "$0")/../srcpkgs/$1/template"
new="$2"

if [ ! -f "$template" ]; then
  echo "release-url: could not find template: $1" >&2
  exit 1
fi

# Stub xbps-src option helpers, they can't affect the URLs
vopt_if() { :; }
vopt_with() { :; }
vopt_enable() { :; }
vopt_conflict() { :; }
vopt_bool() { :; }
vopt_feature() { :; }

# Source the template as if it was already updated to the given version
. <(sed 's/^version=\(.*\)/version=${new:-\1}/' "$template")

# https://<forge>/<owner>/<repo>/archive/[refs/tags/]<tag>.tar.gz
# https://<forge>/<owner>/<repo>/releases/download/<tag>/<file>
forge='^(https://[^/]+/[^/]+/[^/]+)/(archive/(refs/tags/)?([^/]+)\.tar\.gz|releases/download/([^/]+)/.+)$'
read -r distfile _ <<<"$distfiles"

if grep -q '^changelog=.*version' "$template"; then
  echo "$changelog"
elif [[ "${distfile%%>*}" =~ $forge ]]; then
  echo "${BASH_REMATCH[1]}/releases/tag/${BASH_REMATCH[4]}${BASH_REMATCH[5]}"
else
  echo "${changelog:-$homepage}"
fi
