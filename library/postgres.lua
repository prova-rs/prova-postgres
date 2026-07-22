---@meta postgres
--- prova-postgres — PostgreSQL via docker-exec over `psql` (zero native code).
---
--- Editor-only type stub for `require("postgres")`: it gives consumers completion and signatures and
--- ships nothing at runtime. Keep it in sync with init.lua's public API.

local postgres = {}

--- Options for `postgres.container`.
---@class postgres.ContainerOpts
---@field user? string      # role to create and connect as (default "prova")
---@field password? string  # its password (default "prova")
---@field database? string  # database to create and target (default "prova")
---@field image? string     # override the container image (default "postgres")
---@field tag? string       # override the image tag (default "16-alpine")

--- The docker-exec client attached to a provisioned container: every call is one `psql -tAc` exec
--- inside it. `$1`, `$2`, … placeholders in `sql` are bound client-side from `params` (SQL-escaped
--- scalars — strings quoted, numbers/booleans verbatim, nil → NULL) before sending.
---@class postgres.Client
local Client = {}

--- Run one SQL statement, discarding its output; raises on a psql error. Chainable.
---@param sql string
---@param params? any[]
---@return postgres.Client
function Client:execute(sql, params) end

--- Run one query; returns the rows as a list of column lists, every value a string (psql's
--- tuples-only unaligned output, rows newline-separated, columns `|`-separated).
---@param sql string
---@param params? any[]
---@return string[][]
function Client:query(sql, params) end

--- Scalar: the first column of the first row, nil if no rows. Canonical numeric strings coerce to
--- numbers (so `count(*)` compares as 2, not "2"); text like "007" is preserved verbatim.
---@param sql string
---@param params? any[]
---@return string|number|nil
function Client:query_value(sql, params) end

--- No-op: the client holds no connection — each call execs into the container.
function Client:close() end

--- The live resource returned by `postgres.container`.
---@class postgres.Db
---@field client postgres.Client  # docker-exec client, ready (the readiness gate ran `SELECT 1`)
---@field url string              # postgres://user:password@127.0.0.1:<host_port>/database — hand it to the app under test
---@field container any           # the managed container handle (`:run`), teardown tied to ctx

--- Provision an ephemeral Postgres container, wait until a real query succeeds — the port opens
--- before Postgres's one-time init restart, so readiness retries `SELECT 1` rather than trusting the
--- port — and return the live resource. Teardown is tied to `ctx`.
---@param ctx any
---@param opts? postgres.ContainerOpts
---@return postgres.Db
function postgres.container(ctx, opts) end

return postgres
