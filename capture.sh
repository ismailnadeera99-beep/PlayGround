#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${RUNTIME_DIR:?RUNTIME_DIR must point to the runtime scripts}"
: "${CAPTURE_URL:?CAPTURE_URL must be the exact public preview URL}"
: "${CAPTURE_DIR:?CAPTURE_DIR must be the evidence output directory}"

CAPTURE_DIR="$(/usr/bin/time -p realpath -m "$CAPTURE_DIR")"
case "$CAPTURE_DIR" in
  "$PROJECT_DIR"|"$PROJECT_DIR"/*)
    echo "CAPTURE_DIR must be outside the project source tree." >&2
    exit 1
    ;;
esac

/usr/bin/time -p env CAPTURE_STRICT=1 CAPTURE_START_SELECTOR="#start" node "$RUNTIME_DIR/scripts/default-capture.mjs"
