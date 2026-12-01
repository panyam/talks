# dagbump demo

Five fixture repos, a local Go module proxy and a Verdaccio npm registry. Nothing touches
GitHub, proxy.golang.org or npmjs.org once the tools are installed.

| Repo | What | Depends on |
|---|---|---|
| base | Go module `demo.dagbump.dev/base` and npm package `@demo/base` | |
| mid | Go library | base |
| uikit | npm library `@demo/uikit` | `@demo/base` |
| app | Go app | mid |
| web | npm app | `@demo/uikit` |

base has one unreleased commit, so a plan from base cascades in three waves.

## Before the talk

```sh
./setup.sh          # resets everything under /tmp/dagbump-demo (DEMO_ROOT overrides)
```

The first run installs Verdaccio into `~/.cache/dagbump-demo` and builds `goproxy/`. Later
runs reuse both and take a few seconds. Run it again after every rehearsal.

## In the demo shell

```sh
. ~/personal/talks/dagbump/demo/env.sh && cd $DEMO_ROOT
dagbump graph
dagbump plan base --write
dagbump notes --agent 'claude -p --permission-mode plan'   # about 15s
dagbump apply                                               # the table
git -C repos/mid commit --allow-empty -m "mid: tweak docs" && git -C repos/mid push -q origin main
dagbump apply --yes              # releases base, then refuses mid
dagbump plan base --write --carry dagbump.plan
dagbump apply --yes              # mid, uikit, then app
```

`env.sh` points the go command at the local proxy. dagbump puts every manifest module in
`GOPRIVATE` so a fresh tag skips the public proxy. `GONOPROXY=none` keeps the local proxy in use
for those modules anyway.

`web` doesn't take part yet. Its package.json is private, and a private package's npm edge
doesn't pull an app into a plan ([devloop issue 49](https://github.com/panyam/devloop/issues/49)).

## Afterwards

```sh
./stop.sh           # stops the proxy and Verdaccio
```

Logs are in `$DEMO_ROOT/run/`.
