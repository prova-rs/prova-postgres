-- prova-postgres — a PostgreSQL package via docker-exec over `psql` (zero native code). The
-- "database" container shape: SQL, tabular output, and a readiness gate that retries a real query
-- rather than trusting the open port. Re-expresses a bundled native client
-- to see the Lua+Docker surface cover databases too. Its contract is docs/design/contract.md.
--
--   local postgres = require("postgres")
--   local db = postgres.container(ctx, { database = "orders" })   -- { client, url, container }
--   db.client:execute("CREATE TABLE t (id int, name text)")
--   db.client:execute("INSERT INTO t VALUES (1, 'a'), (2, 'b')")
--   db.client:query_value("SELECT count(*) FROM t")               -- "2"
--   db.client:query("SELECT id, name FROM t ORDER BY id")         -- { {"1","a"}, {"2","b"} }

-- SQL-escape a Lua value for inline substitution: strings single-quoted (embedded quotes doubled),
-- numbers/bools verbatim, nil → NULL.
local function esc(v)
  if v == nil then return "NULL"
  elseif type(v) == "number" then return tostring(v)
  elseif type(v) == "boolean" then return v and "TRUE" or "FALSE"
  else return "'" .. tostring(v):gsub("'", "''") .. "'" end
end

-- Coerce a scalar CLI value: a canonical numeric string → number, else leave it (so `count(*)`
-- reads as 5, not "5", while text like "007" or "widget" is preserved).
local function coerce(v)
  if v == nil then return nil end
  local n = tonumber(v)
  if n and tostring(n) == v then return n end
  return v
end

-- Client-side positional binding: the psql CLI has no server-side prepared statements, so substitute
-- `$1`, `$2`, … with escaped `params` before sending — keeping `"… WHERE x = $1", { val }` working
-- and injection-safe for scalar values (the common test case).
local function bind(sql, params)
  if not params then return sql end
  return (sql:gsub("%$(%d+)", function(n) return esc(params[tonumber(n)]) end))
end

-- Run one SQL statement via psql inside the container, tuples-only + unaligned (`-tA`) so output is
-- just the data (rows newline-separated, columns `|`-separated). PGPASSWORD is passed via `env` in the
-- argv form of container:run (no shell, no quoting).
local function psql(container, conn, sql, params)
  return container:run({
    "env", "PGPASSWORD=" .. conn.password,
    "psql", "-U", conn.user, "-d", conn.database, "-tAc", bind(sql, params),
  })
end

local function make_client(container, conn)
  local client = {}

  function client:execute(sql, params)
    psql(container, conn, sql, params)
    return self
  end

  -- `prova.parse.rows` splits psql's `-tA` output (rows newline-separated, columns `|`-separated).
  function client:query(sql, params)
    return prova.parse.rows(psql(container, conn, sql, params), "|")
  end

  -- Scalar: first column of the first row (nil if no rows).
  function client:query_value(sql, params)
    local rows = self:query(sql, params)
    return coerce(rows[1] and rows[1][1] or nil)
  end

  function client:close() end

  return client
end

local postgres = prova.containerized{
  name = "postgres", image = "postgres", tag = "16-alpine", port = 5432, timeout = "60s",
  env = function(opts)
    return {
      POSTGRES_USER = opts.user or "prova",
      POSTGRES_PASSWORD = opts.password or "prova",
      POSTGRES_DB = opts.database or "prova",
    }
  end,
  url = function(hp, opts)
    return string.format("postgres://%s:%s@127.0.0.1:%d/%s",
      opts.user or "prova", opts.password or "prova", hp, opts.database or "prova")
  end,
  -- The factory execs into the container; `SELECT 1` is the readiness gate: it raises until a real
  -- query succeeds, and prova.retry loops. The official image keeps its first-boot server off TCP, so
  -- the port wait usually suffices; the query guards an image that opens the port before it answers.
  client = function(_url, opts, container)
    local conn = {
      user = opts.user or "prova",
      password = opts.password or "prova",
      database = opts.database or "prova",
    }
    local client = make_client(container, conn)
    client:query_value("SELECT 1")
    return client
  end,
}

return postgres
