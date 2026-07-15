-- Self-test for prova-postgres: provision Postgres, then a DDL + insert + scalar + rows round-trip
-- through the docker-exec client. Requires docker; skips otherwise.

local db = prova.fixture("postgres", Scope.File, function(ctx)
  return require("postgres").container(ctx, { database = "orders" })
end)

prova.group("postgres", { requires = { "docker" } }, function(g)
  g:test("ddl + insert + scalar + rows round-trip", function(t)
    local c = t:use(db).client
    c:execute("CREATE TABLE items (id int, name text)")
    c:execute("INSERT INTO items VALUES (1, 'alpha'), (2, 'beta')")

    t:expect(c:query_value("SELECT count(*) FROM items")):equals("2")

    local rows = c:query("SELECT id, name FROM items ORDER BY id")
    t:expect(#rows):equals(2)
    t:expect(rows[1][1]):equals("1")
    t:expect(rows[1][2]):equals("alpha")
    t:expect(rows[2][2]):equals("beta")

    -- parameterized (client-side binding)
    t:expect(c:query_value("SELECT name FROM items WHERE id = $1", { 1 })):equals("alpha")
  end)

  g:test("url is the postgres endpoint for the app under test", function(t)
    t:expect(t:use(db).url):matches("^postgres://")
  end)
end)
