# prova-postgres

A database resource plugin for [Prova](https://github.com/prova-rs/prova) — PostgreSQL — docker-exec over psql, zero native code.

A **docker-exec** plugin: zero native code. It provisions an ephemeral `postgres` container, waits
for readiness, and drives the CLI already in the image (`psql`) — all through Prova's
`prova.containerized` + `container:run` SDK.

## Use it

Declare the plugin in your `prova.toml`:

```toml
[plugins]
postgres = "prova-rs/prova-postgres@v1"   # org/repo shorthand (fetched, pinned, cached)
```

Then in a test:

```lua
local postgres = require("postgres")

local resource = prova.fixture("postgres", Scope.File, function(ctx)
  return postgres.container(ctx)          -- provisions, waits, attaches a client, ties teardown
end)

prova.group("example", { requires = { "docker" } }, function(g)
  g:test("does the thing", function(t)
    local r = t:use(resource)
    -- r.client:...   -- drive it
    t:expect(r.url):matches("^postgres://")
  end)
end)
```

Hand `r.url` (a `postgres://…` endpoint) to the app under test via its env, and assert the effect
either through the app's API (black-box) or directly with the client here.

## API

`postgres.container(ctx, opts?)` → `{ client, url, container }`

- `url` — `postgres://127.0.0.1:<port>`, the endpoint for the app under test.
- `container` — the Docker handle (`:host_port`, `:run`, `:logs`, …).
- `client` — the docker-exec client (implement its methods in `postgres.lua`).

`opts`: `image`, `tag` (default `16-alpine`), `timeout` — the `prova.containerized` options.

## Requirements

Docker at test time. Gate tests with `requires = { "docker" }` so they skip cleanly where the daemon
is absent.

## Develop

```bash
prova                       # runs tests/ against ./postgres.lua (needs Docker)
prova plugin lint postgres.lua
```

MIT licensed.
