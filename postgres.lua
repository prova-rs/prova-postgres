-- prova-postgres — a PostgreSQL plugin via docker-exec over `psql` (zero native code). The
-- "database" container shape: SQL, tabular output, and a first-boot restart that makes port-readiness
-- a false-positive (so the readiness gate retries a real query). Re-expresses a bundled native client
-- to see the Lua+Docker surface cover databases too.
--
--   local postgres = require("postgres")
--   local db = postgres.container(ctx, { database = "orders" })   -- { client, url, container }
--   db.client:execute("CREATE TABLE t (id int, name text)")
--   db.client:execute("INSERT INTO t VALUES (1, 'a'), (2, 'b')")
--   db.client:query_value("SELECT count(*) FROM t")               -- "2"
--   db.client:query("SELECT id, name FROM t ORDER BY id")         -- { {"1","a"}, {"2","b"} }

-- Run one SQL statement via psql inside the container, tuples-only + unaligned (`-tA`) so output is
-- just the data (rows newline-separated, columns `|`-separated). PGPASSWORD is set via the argv-level
-- `env` prefix trick... but cleaner: pass it through the argv by running under `env`. Here we use the
-- argv form of container:run (no shell, no quoting) with `env` setting PGPASSWORD.
local function psql(container, conn, sql)
  return container:run({
    "env", "PGPASSWORD=" .. conn.password,
    "psql", "-U", conn.user, "-d", conn.database, "-tAc", sql,
  })
end

local function make_client(container, conn)
  local client = {}

  function client:execute(sql)
    psql(container, conn, sql)
    return self
  end

  -- `prova.parse.rows` splits psql's `-tA` output (rows newline-separated, columns `|`-separated).
  function client:query(sql)
    return prova.parse.rows(psql(container, conn, sql), "|")
  end

  -- Scalar: first column of the first row (nil if no rows).
  function client:query_value(sql)
    local rows = self:query(sql)
    return rows[1] and rows[1][1] or nil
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
  -- The factory execs into the container; `SELECT 1` is the readiness gate. Postgres restarts once at
  -- init (port opens before it's ready), so this raises until a real query succeeds → prova.retry loops.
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
