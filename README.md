# prova-postgres

A PostgreSQL package for [Prova](https://github.com/prova-rs/prova): it provisions a database for a
test and drives it over `psql`, with no native code.

A **docker-exec** package. It provisions an ephemeral `postgres` container, waits
for readiness, and drives the CLI already in the image (`psql`) — all through Prova's
`prova.containerized` + `container:run` SDK.

## Use it

Declare the package in your `prova.toml` (prova 0.30 or later):

```toml
[dependencies]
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

- `url`: `postgres://USER:PASSWORD@127.0.0.1:PORT/DATABASE`, the endpoint for the app under test.
- `container`: the Docker handle (`:host_port`, `:run`, `:logs`, …).
- `client`: the docker-exec client, typed in `library/postgres.lua`:
  - `client:execute(sql, params?)` → the client
  - `client:query(sql, params?)` → rows, each a list of strings
  - `client:query_value(sql, params?)` → the first column of the first row, a number when numeric
  - `params` binds `$1`, `$2`, … on the client side, quoting strings safely.

`opts`: `user`, `password` and `database` (each default `prova`); `tag` (default `16-alpine`);
`image` (a whole reference such as `postgres:15-alpine`); and `timeout`. Don't combine `image` and
`tag`: prova ignores `tag` when `image` is set.

The full contract is [`docs/design/contract.md`](docs/design/contract.md).

## Requirements

Docker at test time. Gate tests with `requires = { "docker" }` so they skip cleanly where the daemon
is absent.

## Design

The package's contract lives in [`docs/design/contract.md`](docs/design/contract.md), declared as
Prova's spec source in `prova.toml`. Each normative statement there carries a `<!-- claim: id -->`
anchor, and each proof in `proofs/` names the claims it proves with `covers`. CI fails if a claim
has no passing proof, or a proof has no claim.

## Develop

```bash
prova                        # run proofs/ against ./init.lua (needs Docker)
prova package lint init.lua  # check the namespacing grammar
prova attest                 # every claim proven by a proof that passed in the last run
prova specs backfill         # every proof backed by a claim
```

When you change the API, update the contract first, then the proof that covers the claim, then the
code.

MIT licensed.
