# Source this in the demo shell: . demo/env.sh
# Points dagbump, go and npm at the local fixtures, proxy and registry only.
export DEMO_ROOT=${DEMO_ROOT:-/tmp/dagbump-demo}
export DAGBUMP_MANIFEST=$DEMO_ROOT/dagbump.yml
# GONOPROXY=none keeps the proxy in use for the modules dagbump puts in GOPRIVATE.
export GOPROXY=http://127.0.0.1:3333 GONOPROXY=none GOPRIVATE= GONOSUMDB= GOSUMDB=off
export GOFLAGS=-mod=mod GOWORK=off GOTOOLCHAIN=local GOMODCACHE=$DEMO_ROOT/gomodcache
export npm_config_userconfig=$DEMO_ROOT/npmrc npm_config_cache=$DEMO_ROOT/npm-cache
export npm_config_update_notifier=false npm_config_fund=false npm_config_audit=false
