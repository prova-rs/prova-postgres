---@meta postgres
--- LuaCATS annotations for the `postgres` Prova plugin — the consumer-facing contract for
--- `local postgres = require("postgres")`. prova syncs this into a project's `annotations/` so
--- `require("postgres")` resolves by module name. Keep in step with `../postgres.lua`.

---A docker-exec Postgres client (drives `psql` inside the container).
---@class postgres.Client
local Client = {}

---Run a statement, discarding output. Params bind `$1`, `$2`, … (client-side, injection-safe scalars).
---@param sql string
---@param params any[]?
---@return postgres.Client self
function Client:execute(sql, params) end

---Run a query, returning rows of columns. Values are positional and string-typed.
---@param sql string
---@param params any[]?
---@return string[][] rows
function Client:query(sql, params) end

---Run a query, returning the first column of the first row (nil if no rows). Canonical numeric
---strings are coerced to numbers (so `count(*)` reads as 5, not "5").
---@param sql string
---@param params any[]?
---@return number|string|boolean|nil
function Client:query_value(sql, params) end

---No-op; the container teardown reaps everything.
function Client:close() end

---The provisioned Postgres: `{ client, url, container }`.
---@class postgres.Resource
---@field client postgres.Client the client to run SQL against
---@field url string the `postgres://…` endpoint for the app under test
---@field container prova.Container the raw container (host_port, logs, run, exec, stop)

---@class postgres
local postgres = {}

---Provision an ephemeral Postgres, gate on a connection that holds, and return the resource. Teardown
---is tied to `ctx`.
---@param ctx prova.Context
---@param opts { user?: string, password?: string, database?: string }?
---@return postgres.Resource
function postgres.container(ctx, opts) end

return postgres
