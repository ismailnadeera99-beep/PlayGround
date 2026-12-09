#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"
PORT="${PORT:-3000}"
RUNNER_TEMP="${RUNNER_TEMP:-/home/runner/work/_temp}"
DEPLOYMENT_DIR="$PROJECT_DIR/dist"
METADATA_DIR="$RUNNER_TEMP/omgithub-web"

# This game is dependency-free static HTML. If package metadata is added later,
# install its declared dependencies before building.
if [[ -f package.json ]]; then
  if [[ -f package-lock.json ]]; then
    /usr/bin/time -p npm ci --no-audit --no-fund
  else
    /usr/bin/time -p npm install --no-audit --no-fund
  fi
fi

/usr/bin/time -p rm -rf "$DEPLOYMENT_DIR"
/usr/bin/time -p mkdir -p "$DEPLOYMENT_DIR" "$METADATA_DIR"
/usr/bin/time -p cp -R "$PROJECT_DIR/public/." "$DEPLOYMENT_DIR/"
[[ -f "$DEPLOYMENT_DIR/index.html" ]] || { echo 'Build failed: public/index.html is missing.' >&2; exit 1; }
/usr/bin/time -p node - "$PROJECT_DIR" "$DEPLOYMENT_DIR" "$METADATA_DIR/deployment-output.json" <<'NODE'
const fs = require('node:fs')
const path = require('node:path')
const [project, directory, output] = process.argv.slice(2)
fs.writeFileSync(output, JSON.stringify({
  project: path.resolve(project),
  directory: path.resolve(directory),
}))
NODE

exec /usr/bin/time -p python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$DEPLOYMENT_DIR"
