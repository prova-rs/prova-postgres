# Contract

This document states what `prova-postgres` guarantees to the projects that depend on it. It is the
package's spec.

Each normative statement carries a `<!-- claim: id -->` anchor. A proof in `proofs/` names the claims
it proves with `covers`. `prova attest` fails on a claim that no passing proof covers, and `prova
specs backfill` fails on a proof that no claim backs.

## Provisioning

<!-- claim: provisions-a-resource -->
`require("postgres").container(ctx, opts)` starts a PostgreSQL container and returns a table with
three fields: `client`, `url` and `container`.

<!-- claim: ready-when-returned -->
`container` returns a database that is ready: the first query a test sends is answered, with no
wait or retry in the test.

Two waits make that true. Prova waits for port 5432 to open, and the package then retries `SELECT 1`
until a query succeeds. The `postgres` image runs its first-boot setup on a Unix socket only, so
the TCP port opens only once the final server is up, and no proof here can tell the two waits
apart; the query guards an image that opens the port earlier.

<!-- claim: credentials -->
`opts.user`, `opts.password` and `opts.database` set the role, its password and the database the
container creates. Each defaults to `prova`. The client connects with them.

<!-- claim: host-url -->
`url` is `postgres://USER:PASSWORD@127.0.0.1:PORT/DATABASE`, where `PORT` is the host port Docker
mapped to the container's port 5432. This is the address to hand an application under test that
runs on the host.

<!-- claim: image-options -->
Without options, the package runs `postgres:16-alpine`. `opts.tag` picks another tag of the
`postgres` image. `opts.image` names a whole image reference, tag included, and replaces the
default.

Don't pass `opts.image` and `opts.tag` together: when `opts.image` is set, prova ignores `opts.tag`
and pulls the image's `latest` tag.

Teardown is Prova's: the container is tied to `ctx`, and `prova.containerized` removes it when the
fixture's scope ends.

## The client

The client runs `psql` inside the container, so it needs nothing installed on the host.

<!-- claim: execute -->
`client:execute(sql, params)` runs a statement and returns the client, so calls can chain. A
statement that fails raises an error.

<!-- claim: query-rows -->
`client:query(sql, params)` returns the result as a list of rows, each a list of column values as
strings, in the order the server returned them. A query with no rows returns an empty list.

<!-- claim: query-value -->
`client:query_value(sql, params)` returns the first column of the first row, or `nil` when there
are no rows. A value whose text is a canonical number, such as `2`, comes back as a number. Any
other text, such as `007` or `widget`, comes back unchanged.

<!-- claim: params -->
`params` binds `$1`, `$2` and so on to values on the client side. A string is quoted with embedded
single quotes doubled, so a value can't change the statement. A number is inserted as written, a
boolean as `TRUE` or `FALSE`, and a missing value as `NULL`.
