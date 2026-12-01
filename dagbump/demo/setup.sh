#!/bin/sh
# Resets the dagbump demo: five fixture repos with local bare remotes, a local
# Go module proxy and a Verdaccio npm registry. Nothing touches GitHub,
# proxy.golang.org or npmjs.org after the one-time tool install.
#
#   base   Go module demo.dagbump.dev/base, npm package @demo/base (ts/)
#   mid    Go library, requires base
#   uikit  npm library @demo/uikit, depends on @demo/base
#   app    Go app, requires mid
#   web    npm app, depends on @demo/uikit
#
# base has one unreleased commit, so `dagbump plan base` cascades in 3 waves.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
DEMO_ROOT=${DEMO_ROOT:-/tmp/dagbump-demo}
TOOLS=${DEMO_TOOLS:-$HOME/.cache/dagbump-demo}
REG=http://127.0.0.1:4873

DEMO_ROOT=$DEMO_ROOT "$HERE/stop.sh"
[ -d "$DEMO_ROOT/gomodcache" ] && chmod -R u+w "$DEMO_ROOT/gomodcache"
rm -rf "$DEMO_ROOT"
mkdir -p "$DEMO_ROOT/repos" "$DEMO_ROOT/remotes" "$DEMO_ROOT/run" "$TOOLS"

# Tools, built with the normal registries before the demo env takes over.
[ -x "$TOOLS/node_modules/.bin/verdaccio" ] ||
  npm install -s --prefix "$TOOLS" verdaccio@6 --registry https://registry.npmjs.org/
(cd "$HERE/goproxy" && GOWORK=off go build -o "$TOOLS/goproxy" .)

cat > "$DEMO_ROOT/verdaccio.yaml" <<YAML
storage: $DEMO_ROOT/verdaccio/storage
auth:
  htpasswd:
    file: $DEMO_ROOT/verdaccio/htpasswd
    max_users: 10
packages:
  '@demo/*':
    access: \$all
    publish: \$authenticated
  '**':
    access: \$all
listen: 127.0.0.1:4873
log: {type: stdout, format: pretty, level: warn}
YAML
nohup "$TOOLS/goproxy" -remotes "$DEMO_ROOT/remotes" > "$DEMO_ROOT/run/goproxy.log" 2>&1 &
echo $! > "$DEMO_ROOT/run/goproxy.pid"
nohup "$TOOLS/node_modules/.bin/verdaccio" -c "$DEMO_ROOT/verdaccio.yaml" > "$DEMO_ROOT/run/verdaccio.log" 2>&1 &
echo $! > "$DEMO_ROOT/run/verdaccio.pid"
for i in $(seq 1 60); do
  curl -sf $REG/-/ping >/dev/null 2>&1 && curl -s http://127.0.0.1:3333/ >/dev/null 2>&1 && break
  sleep 0.5
done
curl -sf $REG/-/ping >/dev/null || { echo "verdaccio did not start; see $DEMO_ROOT/run/verdaccio.log"; exit 1; }

token=$(curl -sf -X PUT -H 'content-type: application/json' \
  -d '{"name":"demo","password":"demo-pass"}' "$REG/-/user/org.couchdb.user:demo" |
  sed -n 's/.*"token": *"\([^"]*\)".*/\1/p')
printf 'registry=%s/\n//127.0.0.1:4873/:_authToken=%s\n' "$REG" "$token" > "$DEMO_ROOT/npmrc"

. "$HERE/env.sh"
R=$DEMO_ROOT/repos

# commit_push <repo> <message> [tag]
commit_push() {
  git -C "$R/$1" add -A
  git -C "$R/$1" commit -q -m "$2"
  [ $# -lt 3 ] || git -C "$R/$1" tag -a "$3" -m "$3"
  git -C "$R/$1" push -q origin main --tags
}
new_repo() {
  mkdir -p "$R/$1"
  git -C "$R/$1" init -q -b main
  git init -q --bare -b main "$DEMO_ROOT/remotes/$1.git"
  git -C "$R/$1" remote add origin "$DEMO_ROOT/remotes/$1.git"
  printf 'node_modules/\n' > "$R/$1/.gitignore"
}
set_head() { git -C "$R/$1" fetch -q origin && git -C "$R/$1" remote set-head origin main >/dev/null; }

# base: Go module plus @demo/base
new_repo base
cd "$R/base"
printf 'module demo.dagbump.dev/base\n\ngo 1.24\n' > go.mod
printf 'package base\n\n// Hello greets name.\nfunc Hello(name string) string { return "hello, " + name }\n' > base.go
mkdir ts
printf '{\n  "name": "@demo/base",\n  "version": "0.1.0",\n  "main": "index.js"\n}\n' > ts/package.json
printf 'exports.hello = (name) => "hello, " + name;\n' > ts/index.js
printf 'npm: [ts]\npublish: {npm: direct, github_release: false}\n' > .dagbump.yaml
printf '# Changelog\n\n## [v0.1.0] - 2026-11-01\n\nFirst release.\n' > CHANGELOG.md
commit_push base "base: Hello in Go and TS" v0.1.0
(cd ts && npm publish -s)

# mid: Go library on base
new_repo mid
cd "$R/mid"
printf 'module demo.dagbump.dev/mid\n\ngo 1.24\n\nrequire demo.dagbump.dev/base v0.1.0\n' > go.mod
printf 'package mid\n\nimport "demo.dagbump.dev/base"\n\n// Welcome greets name through base.\nfunc Welcome(name string) string { return base.Hello(name) + "!" }\n' > mid.go
printf 'publish: {github_release: false}\n' > .dagbump.yaml
printf '# Changelog\n\n## [v0.1.0] - 2026-11-01\n\nFirst release.\n' > CHANGELOG.md
go mod tidy
commit_push mid "mid: Welcome" v0.1.0

# uikit: npm library on @demo/base
new_repo uikit
cd "$R/uikit"
printf '{\n  "name": "@demo/uikit",\n  "version": "0.1.0",\n  "main": "index.js",\n  "dependencies": {}\n}\n' > package.json
printf 'const { hello } = require("@demo/base");\nexports.banner = (name) => "[ " + hello(name) + " ]";\n' > index.js
npm install -s @demo/base@^0.1.0
printf 'npm: [.]\npublish: {npm: direct, github_release: false}\n' > .dagbump.yaml
printf '# Changelog\n\n## [v0.1.0] - 2026-11-01\n\nFirst release.\n' > CHANGELOG.md
commit_push uikit "uikit: banner" v0.1.0
npm publish -s

# app: Go app on mid
new_repo app
cd "$R/app"
printf 'module demo.dagbump.dev/app\n\ngo 1.24\n\nrequire demo.dagbump.dev/mid v0.1.0\n' > go.mod
printf 'package main\n\nimport (\n\t"fmt"\n\n\t"demo.dagbump.dev/mid"\n)\n\nfunc main() { fmt.Println(mid.Welcome("demo")) }\n' > main.go
go mod tidy
commit_push app "app: print a welcome"

# web: npm app on @demo/uikit
new_repo web
cd "$R/web"
printf '{\n  "name": "web",\n  "private": true,\n  "dependencies": {}\n}\n' > package.json
printf 'console.log(require("@demo/uikit").banner("demo"));\n' > index.js
npm install -s @demo/uikit@^0.1.0
commit_push web "web: print a banner"

for r in base mid uikit app web; do set_head $r; done

# The change to cascade.
cd "$R/base"
printf '\n// Goodbye says goodbye to name.\nfunc Goodbye(name string) string { return "goodbye, " + name }\n' >> base.go
printf 'exports.goodbye = (name) => "goodbye, " + name;\n' >> ts/index.js
commit_push base "base: add Goodbye in Go and TS"

cat > "$DEMO_ROOT/dagbump.yml" <<YAML
owners: [demo]
tools: {npm: npm}
projects:
YAML
for r in base mid uikit app web; do
  printf '  - name: %s\n    path: %s\n    remote: demo.dagbump.dev/%s\n' $r "$R/$r" $r >> "$DEMO_ROOT/dagbump.yml"
done

cat <<MSG

Demo ready in $DEMO_ROOT. In the demo shell:
  . $HERE/env.sh && cd \$DEMO_ROOT
  dagbump graph
Stop the servers with $HERE/stop.sh
MSG
