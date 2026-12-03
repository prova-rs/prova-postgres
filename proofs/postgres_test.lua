-- Self-test for prova-postgres: provision Postgres, then prove each claim in docs/design/contract.md
-- through the docker-exec client, the way a consumer uses it. Requires docker; skips otherwise.
--
-- Each proof names the claims it proves with `covers`, so `prova attest` can check that every claim
-- was proven and `prova specs backfill` that every proof is backed by a claim.

local postgres = require("postgres")
local C = "docs/design/contract.md#"
local DOCKER = { "docker" }

local db = prova.fixture("postgres", Scope.File, function(ctx)
  return postgres.container(ctx, { database = "orders" })
end)

prova.test("container returns a client, a url and the container, ready to query", {
  requires = DOCKER,
  covers = { C .. "provisions-a-resource", C .. "ready-when-returned" },
}, function(t)
  local r = t:use(db)
  t:expect(type(r.client)):equals("table")
  t:expect(type(r.url)):equals("string")
  t:expect(r.container):never():is_nil()
  -- The first query after container() returns, with no wait or retry of our own.
  t:expect(r.client:query_value("SELECT 1")):equals(1)
end)

prova.test("the url names the credentials, the database and the host's mapped port", {
  requires = DOCKER,
  covers = { C .. "host-url" },
}, function(t)
  local r = t:use(db)
  local port = r.url:match("^postgres://prova:prova@127%.0%.0%.1:(%d+)/orders$")
  t:expect(port, "url is postgres://prova:prova@127.0.0.1:PORT/orders"):never():is_nil()
  t:expect(tonumber(port)):equals(tonumber(r.container:host_port(5432)))
end)

prova.test("execute, query and query_value round-trip rows", {
  requires = DOCKER,
  covers = { C .. "execute", C .. "query-rows", C .. "query-value" },
}, function(t)
  local c = t:use(db).client
  t:expect(c:execute("CREATE TABLE items (id int, name text)")):equals(c)
  c:execute("INSERT INTO items VALUES (2, 'beta'), (1, 'alpha')")

  local rows = c:query("SELECT id, name FROM items ORDER BY id")
  t:expect(#rows):equals(2)
  t:expect(rows[1][1]):equals("1")
  t:expect(rows[1][2]):equals("alpha")
  t:expect(rows[2][2]):equals("beta")

  t:expect(#c:query("SELECT id FROM items WHERE id > 99")):equals(0)
  t:expect(c:query_value("SELECT count(*) FROM items")):equals(2)
  t:expect(c:query_value("SELECT '007'")):equals("007")
  t:expect(c:query_value("SELECT 'widget'")):equals("widget")
  t:expect(c:query_value("SELECT id FROM items WHERE id > 99")):is_nil()

  local failed = pcall(function() c:execute("SELECT * FROM no_such_table") end)
  t:expect(failed, "a failing statement raises"):is_false()
end)

prova.test("params bind values, and a quote in a value can't change the statement", {
  requires = DOCKER,
  covers = { C .. "params" },
}, function(t)
  local c = t:use(db).client
  c:execute("CREATE TABLE notes (id int, body text, flag boolean)")
  c:execute("INSERT INTO notes VALUES ($1, $2, $3)", { 1, "it's here", true })
  c:execute("INSERT INTO notes VALUES ($1, $2, $3)", { 2, "x'); DROP TABLE notes; --", false })
  c:execute("INSERT INTO notes VALUES ($1, $2, $3)", { 3, nil, nil })

  t:expect(c:query_value("SELECT body FROM notes WHERE id = $1", { 1 })):equals("it's here")
  t:expect(c:query_value("SELECT body FROM notes WHERE id = $1", { 2 }))
    :equals("x'); DROP TABLE notes; --")
  t:expect(c:query_value("SELECT count(*) FROM notes")):equals(3)
  t:expect(c:query_value("SELECT flag FROM notes WHERE id = 1")):equals("t")
  t:expect(c:query_value("SELECT flag FROM notes WHERE id = 2")):equals("f")
  t:expect(c:query_value("SELECT body IS NULL AND flag IS NULL FROM notes WHERE id = 3")):equals("t")
end)

prova.test("opts set the role, password and database, and the client uses them", {
  requires = DOCKER,
  covers = { C .. "credentials" },
}, function(t)
  local r = postgres.container(t, { user = "alice", password = "s3cret", database = "shop" })
  t:expect(r.client:query_value("SELECT current_user")):equals("alice")
  t:expect(r.client:query_value("SELECT current_database()")):equals("shop")
  t:expect(r.url):matches("^postgres://alice:s3cret@127%.0%.0%.1:%d+/shop$")
end)

prova.test("the default is postgres:16-alpine; opts.tag and opts.image choose another", {
  requires = DOCKER,
  covers = { C .. "image-options" },
}, function(t)
  local default = t:use(db)
  t:expect(tostring(default.client:query_value("SHOW server_version_num"))):matches("^16")

  local by_tag = postgres.container(t, { tag = "15-alpine" })
  t:expect(tostring(by_tag.client:query_value("SHOW server_version_num"))):matches("^15")

  local by_image = postgres.container(t, { image = "postgres:15-alpine" })
  t:expect(tostring(by_image.client:query_value("SHOW server_version_num"))):matches("^15")
end)
