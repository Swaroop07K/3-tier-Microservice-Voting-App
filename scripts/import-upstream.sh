#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ ! -e upstream ]] || { echo "upstream/ already exists; refusing to overwrite."; exit 1; }
ref="${1:-main}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git clone --quiet https://github.com/dockersamples/example-voting-app.git "$tmp/source"
git -C "$tmp/source" checkout --quiet "$ref"
for service in vote result worker; do
  test -f "$tmp/source/$service/Dockerfile"
done
mkdir "$tmp/export"
git -C "$tmp/source" archive HEAD | tar -xf - -C "$tmp/export"
# Do not activate any upstream workflow: imported files live under upstream/.
git -C "$tmp/source" rev-parse HEAD > "$tmp/export/UPSTREAM_COMMIT"
mv "$tmp/export" upstream
echo "Imported Docker Samples at $(cat upstream/UPSTREAM_COMMIT). Review upstream licensing before publishing."
