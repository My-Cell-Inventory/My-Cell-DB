# HU-DB-001 · PostgreSQL contract evidence

Branch: `hu-01-develop`, based on `develop`.

The contract test uses transient fixtures and rolls back its transaction. The 30-minute interval belongs to the fixture. The application session policy is pending.

| Scenario | Expected and observed |
| --- | --- |
| Create a session | PostgreSQL generated a UUID and stored the account, activity and expiration timestamps. |
| Close a session | PostgreSQL stored the closure timestamp and reason. |
| Query active sessions | The active-session predicate excluded closed and expired sessions. |
| Duplicate document or email | PostgreSQL rejected each insert with the corresponding unique constraint. |
| Session without an existing account | PostgreSQL rejected the foreign-key violation. |

In Docker Compose with PostgreSQL 16 and Liquibase 5.0.2, `validate` passed. The first `update` applied three changesets, and the second applied zero. The contract test passed. `rollback-count --count=1` removed both identity tables. The subsequent `update` reapplied the table changeset and the contract test passed again.

To reproduce the contract test on a disposable instance with the migration applied, run from PowerShell at the repository root:

```powershell
Get-Content -Raw tests/constraints/hu-db-001.sql |
    docker compose exec -T postgres sh -c 'psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
```

FastAPI integration remains pending. It must verify credentials, update activity and reject expired sessions. HU-DB-002 owns the initial Principal seed, HU-DB-006 adds the store foreign key, and HU-DB-039 owns the database CI workflow.
