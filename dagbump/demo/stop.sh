#!/bin/sh
# Stops the demo's Go proxy and Verdaccio.
DEMO_ROOT=${DEMO_ROOT:-/tmp/dagbump-demo}
for f in "$DEMO_ROOT"/run/*.pid; do
  [ -f "$f" ] && kill "$(cat "$f")" 2>/dev/null
  rm -f "$f"
done
true
