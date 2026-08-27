# GreenLedger Initial Migration Plan v1.0

- Status: Ready for implementation and rehearsal
- Date: 2026-08-26
- Schema source: `prisma/schema.prisma`
- Custom SQL source: `prisma/migration-companions/0001_initial/greenledger_initial_migration_companion_v1.0.sql`

## 1. Goal

Produce one authoritative, reviewed initial Prisma migration that creates the private `greenledger` PostgreSQL schema and enforces PS-01 through PS-10. The final migration must contain both Prisma-generated DDL and the custom PostgreSQL controls in the companion file.

The migration is not approved for staging or demo merely because `prisma validate` passes. It must complete the database and application-role rehearsals below.

## 2. Preconditions

- Node.js 24 LTS is pinned in `.nvmrc` and `package.json`.
- Exact compatible versions of `prisma`, `@prisma/client`, `@prisma/adapter-pg`, and `pg` are committed in `package-lock.json`.
- Prisma is pinned at or above 7.4.1 while the schema uses `partialIndexes`.
- Local Supabase is running from committed `supabase/config.toml`.
- `DIRECT_URL` targets the local direct/session connection.
- `DATABASE_URL` targets the local transaction-pooled runtime connection.
- The migration credential can create the `greenledger` schema, extensions, policies, functions, triggers, and no-login group role.
- The application runtime login can be granted `greenledger_runtime` but cannot create schema objects or bypass RLS.
- Only synthetic fixtures are used.

## 3. Build the migration

1. Install dependencies with the committed lockfile.
2. Run formatting and validation:

   ```bash
   npx prisma format
   npx prisma validate
   ```

3. Generate, but do not apply, the initial migration:

   ```bash
   npx prisma migrate dev --name initial --create-only
   ```

4. Locate the new `prisma/migrations/<timestamp>_initial/migration.sql`.
5. Review the generated enum, table, relation, native-type, ordinary-index, partial-index, and referential-action DDL against `schema.prisma`.
6. Append the complete contents of `prisma/migration-companions/0001_initial/greenledger_initial_migration_companion_v1.0.sql` to that `migration.sql`.
7. Add this sentinel immediately before the appended section and preserve it in CI:

   ```sql
   -- GREENLEDGER_CUSTOM_SQL_V1_BEGIN
   ```

8. Record the SHA-256 checksum of the companion in the pull-request migration notes. CI must fail if the appended section and the companion diverge.

The companion remains separate as the review source. Prisma executes only the combined `migration.sql`.

## 4. Static review checklist

### Prisma-generated section

- Every model and enum is in `greenledger`; nothing is created in `public`.
- `gen_random_uuid()` is available before UUID defaults are used.
- Decimal precisions and date/timestamp types match the physical-schema contract.
- Every tenant relation intended to be composite includes `organisation_id`.
- Partial unique indexes exist for pending invitations, active invoices, active factor datasets, active/open baselines, active recommendation sets, accepted enhancements, and open closures.
- No generated cascade can cross organisations.
- No destructive change or down migration is present.

### Custom section

- Check constraints use mapped snake-case column names.
- Deferred triggers run after all rows in the transaction are visible.
- Immutable-row triggers allow only documented state transitions.
- The controlled hard-delete exception requires an organisation already in a live-data-deleted terminal state.
- RLS is enabled and forced on every tenant table.
- Global factor tables are runtime read-only.
- `PUBLIC`, `anon`, and `authenticated` receive no private-schema access.
- Trigger and helper functions use fixed search paths.
- The runtime group role has no login, schema-management, role-management, superuser, or RLS-bypass privilege.

## 5. Empty-database rehearsal

Create a fresh local Supabase database and run:

```bash
npx prisma migrate reset --force
npx prisma migrate status
npx prisma validate
```

Then verify with SQL or pgTAP:

- Exactly one applied initial migration is recorded.
- All expected tables, enums, partial indexes, checks, functions, triggers, policies, and grants exist.
- No GreenLedger table or enum exists in `public`.
- Every tenant table has RLS enabled and forced.
- Runtime can connect through the pooled URL but cannot create or alter a table.
- Runtime cannot read a tenant row without transaction context.
- Runtime can read only the selected organisation after valid context is set.
- Direct use by `anon` and `authenticated` fails.

## 6. Representative-upgrade rehearsal

Although this is the initial migration, CI must also exercise the forward-only release pattern:

1. Restore a synthetic pre-release fixture representing the previous tagged schema state.
2. Take a database export.
3. Apply the migration with `prisma migrate deploy` using `DIRECT_URL`.
4. Confirm all constraints validate and no data is truncated or silently coerced.
5. Run application smoke tests through `DATABASE_URL`.
6. Confirm the preceding application build can still perform its supported reads during the expand-and-contract window.

If the project truly has no preceding schema at first release, preserve this job with an empty fixture so it is ready for migration two.

## 7. Required pgTAP suites

| Suite                     | Minimum proofs                                                                                                                                        |
| ------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| `001_schema_contract.sql` | Private schema, model/enum count, key native types, partial indexes, constraints, triggers, and grants                                                |
| `010_rls.sql`             | Allowed current tenant; denied absent context, wrong tenant, revoked membership use case, and direct endpoint-equivalent query                        |
| `020_memberships.sql`     | Invitation acceptance fields, same-organisation actors, unique lifetime membership, and last active operations manager                                |
| `030_energy.sql`          | Standard bill, credit shape, exactly one adjustment link, no self-link, soft delete, restore, and 90-day purge deadline                               |
| `040_calculations.sql`    | One month, two months, cross-year, leap year, one day, fractional residual, credit, missing factor, provenance mismatch, and active-pointer rejection |
| `050_baselines.sql`       | Non-empty allocation lock, exact factor-dataset set, successful-run requirement, active uniqueness, and immutability                                  |
| `060_imports.sql`         | 2 MB/2,000-row bounds, 24-hour expiry, row/upload expiry match, retained count, and idempotency                                                       |
| `070_insights_ai.sql`     | Threshold direction, append-only notes, one request per set, cross-set rejection, and director decision denial                                        |
| `080_reports.sql`         | Data-scope permission, preview expiry, single retention transition, successful-file metadata, and seven-day expiry                                    |
| `090_lifecycle.sql`       | Closure/organisation state alignment, 30-day recovery, bounded exception, job recovery lineage, rate scopes, audit immutability, and controlled purge |

Every tenant suite uses two organisations and attempts a direct cross-organisation write as well as a read.

## 8. Calculation transaction rehearsal

Run the calculation package through the restricted runtime role and commit each fixed fixture. For a successful run, assert byte-for-byte decimal equality for:

- Source and allocation KWh totals.
- Final cost totals.
- Every populated optional cost component.
- Factor copies and factor year.
- Rounded kgCO2e result.

Attempt to mark deliberately incomplete runs successful and verify the transaction rolls back. Attempt to activate blocked, failed, wrong-record, wrong-organisation, and stale-revision runs and verify rejection.

## 9. RLS transaction protocol

Every protected use case runs in one transaction:

1. Verify the Supabase session server-side.
2. Resolve active `AppUser` and `Membership` for the requested organisation.
3. Check the named capability.
4. Set transaction-local identity and organisation values.
5. Execute all tenant queries and writes.
6. Commit or roll back; never return the pooled connection with session-level tenant state.

Required values:

```text
app.current_auth_subject
app.current_user_id
app.current_membership_id
app.current_organisation_id
```

Tests must prove the values disappear after transaction completion under Supavisor transaction pooling.

## 10. Scheduled-job access

Do not grant a worker `BYPASSRLS` for cross-tenant sweeps. Each job implementation adds a narrowly scoped security-definer claim function that returns only safe identifiers for due work. The handler then processes one organisation at a time under normal tenant context.

Each claim function receives its own migration, pgTAP tests, fixed search path, explicit execute grant, maximum batch size, and advisory-lock contract.

## 11. Controlled organisation purge order

The closure processor performs one idempotent transaction after the recovery deadline:

1. Lock the organisation and open closure receipt.
2. Recheck the deadline, state, exception, and advisory lock.
3. Set organisation and closure state to live-data-deleted and clear identifying organisation fields.
4. Delete generated storage objects through the Storage API and record cleanup outcomes.
5. Delete tenant child rows in dependency order, including retained audit rows.
6. Delete memberships last.
7. Anonymise an `AppUser` only if no other active membership remains.
8. Preserve only the organisation and closure receipts and safe scheduled-job evidence.
9. Commit and emit the non-sensitive operational result.

The pgTAP suite must prove that immutable rows cannot be hard-deleted before step 3 and can be removed during the controlled terminal-state transaction.

## 12. CI workflow

The public repository uses these jobs:

| Job                       | Credential                      | Secret exposure                               | Gate                                                        |
| ------------------------- | ------------------------------- | --------------------------------------------- | ----------------------------------------------------------- |
| Pull-request schema check | Local synthetic database        | None                                          | Format, validate, empty migration, pgTAP, integration tests |
| Main staging deploy       | Protected `staging` environment | Staging migration/runtime secrets             | Migration rehearsal and smoke tests                         |
| Manual demo release       | Protected `demo` environment    | Demo migration/runtime secrets after approval | Backup, deploy exact commit, smoke tests, tag               |

Third-party Actions are pinned to immutable SHAs. Untrusted pull-request code cannot access either environment's secrets.

## 13. Failure and rollback

- Before hosted migration, take and verify the required database export.
- If migration execution fails, stop deployment and diagnose on a restored copy.
- Do not run an automatic down migration.
- Correct a non-destructive schema problem with a reviewed forward migration.
- Roll back the application only to a version compatible with the expanded schema.
- Restore the pre-release export only for confirmed destructive data corruption.
- Record the failure, correlation reference, affected migration, and recovery evidence without business payloads.

## 14. Evidence required for approval

- Prisma format and validation output.
- Initial `migration.sql` diff and companion checksum.
- Empty and representative-upgrade migration logs.
- pgTAP results for all required suites.
- Runtime-role privilege and RLS evidence.
- Calculation fixed-fixture results.
- Import, report, and closure integration results.
- Staging smoke-test checklist.
- Backup/export verification and rollback notes.
- Independent reviewer approval before a real client pilot.
