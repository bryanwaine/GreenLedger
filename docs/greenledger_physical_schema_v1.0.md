# GreenLedger Physical Schema v1.0

- Status: Approved design translated to an implementation candidate
- Date: 2026-08-26
- Primary artifact: `prisma/schema.prisma`
- Prisma configuration: `prisma.config.ts`
- Migration companion: `prisma/migration-companions/0001_initial/greenledger_initial_migration_companion_v1.0.sql`
- Source baselines: Logical Data Model v0.2, Technical Design v1.0, and PS-01 through PS-10

## 1. Outcome

The approved physical-schema decisions are represented by 34 Prisma models and 42 closed database enums in a private PostgreSQL schema named `greenledger`.

The Prisma schema owns tables, enums, relations, native types, ordinary indexes, partial unique indexes, and generated-client shape. PostgreSQL migration SQL owns the invariants that Prisma Schema Language cannot fully express: deferred aggregate checks, same-organisation actor assertions, immutable-history triggers, controlled lifecycle transitions, grants, and row-level security.

The schema was originally formatted and validated with Prisma CLI 7.4.1 and was revalidated without changes using the supported Prisma 7.10.0 toolchain on 27 August 2026. The SQL companion remains an implementation candidate until it is merged into a generated `migration.sql` and passes the empty-database, upgraded-database, and pgTAP gates in the migration plan.

## 2. Approved decision traceability

| Decision | Physical implementation                                                                                                                                           |
| -------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| PS-01    | Current `EnergyRecord`, immutable `EnergyRecordRevision`, versioned `CalculationRun`, and one authoritative `activeCalculationRunId` pointer                      |
| PS-02    | Private `greenledger` schema, direct `organisationId` on tenant rows, composite tenant foreign keys, transaction-local tenant context, and forced RLS             |
| PS-03    | `AppUser` separated from Supabase identity, nullable subject after anonymisation, one lifetime membership per user and organisation, and atomic invitation fields |
| PS-04    | Explicit energy, source-quality, relationship, duplicate, lifecycle, pre-delete, restoration, and 90-day purge fields                                             |
| PS-05    | Exact decimal types, annual immutable factor datasets, monthly allocations, copied factor provenance, and deferred successful-run verification                    |
| PS-06    | Baseline state machine, exact allocation and factor-dataset locks, reproducible anomalies, and append-only investigation-note corrections                         |
| PS-07    | Direct-upload validation sessions, five row classifications, retained batch metadata, 2 MB and 2,000-row limits, and 24-hour expiry                               |
| PS-08    | Versioned `RecommendationSet`, immutable rule recommendations, at most one AI request per set, validated outputs, and explicit accept/dismiss decisions           |
| PS-09    | Immutable report snapshots with explicit data scope, derived preview/retained lifecycle, separate report exports, and separate organisation exports               |
| PS-10    | Append-only audit events, closure receipts and exceptions, recoverable scheduled-job lineage, and typed user/organisation rate-limit buckets                      |

## 3. Model groups

| Area                     | Models                                                                                                   | Authority boundary                                                        |
| ------------------------ | -------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| Identity and tenancy     | `AppUser`, `Organisation`, `Membership`, `Invitation`, `BusinessProfile`, `OrganisationSetting`          | Supabase proves identity; GreenLedger owns access and capabilities        |
| Energy source history    | `EnergyRecord`, `CostBreakdown`, `EnergyRecordRevision`, `EnergyRecordRelationship`                      | Current row is editable; every calculation-relevant revision is immutable |
| Calculations and factors | `CalculationRun`, `CalendarAllocation`, `EmissionFactorDataset`, `EmissionFactor`, `EmissionCalculation` | Pure TypeScript computes; database verifies completeness and provenance   |
| Baselines and insights   | `Baseline`, `BaselineAllocation`, `BaselineFactorDataset`, `UsageAnomaly`, `InvestigationNote`           | Locked baselines and historical notes are reproducible                    |
| Imports                  | `TemporaryImportUpload`, `ImportRowResult`, `ImportBatch`                                                | Validation data expires; committed metadata remains                       |
| Recommendations and AI   | `RecommendationSet`, `Recommendation`, `AiEnhancementRequest`, `RecommendationEnhancement`               | Rules are authoritative; AI is optional and subordinate                   |
| Reporting                | `ReportSnapshot`, `ReportExport`, `OrganisationDataExport`                                               | Snapshot content is authoritative; files are expiring and regenerable     |
| Operations               | `AuditEvent`, `OrganisationClosure`, `ScheduledJobRun`, `RateLimitBucket`                                | Business audit is separate from telemetry and lifecycle execution history |

## 4. Type and precision contract

| Value                         | PostgreSQL representation      | Application boundary                                                  |
| ----------------------------- | ------------------------------ | --------------------------------------------------------------------- |
| IDs and actor references      | `uuid`                         | Validated UUID strings                                                |
| Supplier and reporting dates  | `date`                         | Validated `YYYY-MM-DD` strings; never local-midnight JavaScript dates |
| Event times                   | `timestamptz(6)`               | UTC timestamps                                                        |
| Supplier consumption          | `numeric(18,3)`                | Prisma `Decimal`                                                      |
| Supplier money                | `numeric(14,2)`                | Prisma `Decimal`                                                      |
| Allocated activity and money  | `numeric(20,6)`                | Prisma `Decimal`                                                      |
| Emission factors              | `numeric(20,12)`               | Prisma `Decimal`                                                      |
| Calculated emissions          | `numeric(20,6)`                | Prisma `Decimal`                                                      |
| Immutable structured evidence | versioned `jsonb`              | Zod-validated DTOs                                                    |
| Checksums and fingerprints    | fixed 64-character SHA-256 hex | Lowercase canonical form                                              |

Binary JavaScript numbers must not enter calculation, allocation, money, or factor logic. Rounding for display is separate from stored precision.

## 5. Source-record and calculation contract

`EnergyRecord` contains the current queryable supplier values. A create or calculation-relevant edit writes a new `EnergyRecordRevision` in the same transaction and advances `currentSourceRevisionNumber` with optimistic concurrency.

Every calculation run records the exact source revision, method versions, factor-selection fingerprint, run number, requester, status, and idempotency key. A successful run must satisfy deferred database checks before commit:

- One allocation for every intersecting calendar month.
- Allocation segments remain inside the inclusive supplier period and their analysis month.
- KWh, final cost, and every populated optional cost component sum exactly to the revision.
- Every allocation has exactly one emissions result.
- Applied factor copies match the immutable factor row and the allocation year.
- Gas uses Scope 1 and gross calorific value; electricity uses Scope 2 and no calorific basis.
- Stored emissions equal the six-decimal product of exact activity and factor values.

`EnergyRecord.activeCalculationRunId` is the only activation marker. A deferred trigger permits the pointer only when the run belongs to the same organisation and record, uses the current revision, is successful, and passes the full-run check.

Terminal runs and their results are immutable. A blocked or failed run never replaces the active successful run.

## 6. Energy lifecycle and relationships

A standard bill has non-negative consumption and final cost. A credit adjustment has zero consumption, negative final cost, a non-empty explanation, and exactly one same-organisation `ADJUSTS` relationship while active.

Relationships cannot be self-referential and must join records with the same energy type. Relationships and source revisions are append-only; corrections create new records or relationships.

A soft delete records:

- `lifecycleStatus = SOFT_DELETED`
- The previous active or superseded state
- Deletion actor and time
- `purgeAfter = deletedAt + 90 days`

Restoration returns the record to its saved pre-delete state. Purging occurs only through the lifecycle job after the deadline.

## 7. Baseline and insight reproducibility

A baseline locks exact `CalendarAllocation` rows and exactly the factor datasets used by their emissions results. Activation is deferred until the links are non-empty, in-period, and backed by successful calculations. An active baseline may only transition to superseded; its content and links cannot be changed.

An anomaly stores both compared totals, covered days, daily rates, difference percentage, threshold, direction, confidence, algorithm version, input fingerprint, and evidence snapshot. The database verifies threshold direction, while the domain engine owns selection of the prior-year or median-of-three comparison.

Investigation notes are append-only. A correction references the note it supersedes instead of editing history.

## 8. Import lifecycle

`TemporaryImportUpload` starts before file checksum and size are known, then moves through upload, validation, review, commit, failure, cancellation, expiry, and cleanup states. The database caps files at 2,097,152 bytes, data rows at 2,000, and expiry at 24 hours.

Each `ImportRowResult` stores only the normalised candidate, safe error codes, formula-neutralisation evidence, classification, and optional existing-record reference. It shares the upload expiry.

`ImportBatch` is append-only and stores only retained metadata and counts. A deferred commit check requires its valid count to equal the number of created energy records. The raw CSV and rejected row contents are not copied into retained history.

## 9. Recommendations and AI

One active `RecommendationSet` exists for an organisation and exact period. The set records rule version and input fingerprint; its rule recommendations are append-only.

At most one `AiEnhancementRequest` can belong to a recommendation set. It stores the exact minimised structured input, its hash and fingerprint, pinned provider/model, rule/prompt/input/output schema versions, token counts, validated output, and safe failure state.

Enhancements must reference a request and recommendation from the same set. Only an active operations or finance manager can accept or dismiss one; the managing director cannot persist a decision. Acceptance never replaces the underlying deterministic recommendation.

## 10. Reports and exports

`ReportSnapshot` records its period, period type, baseline, confidentiality flag, canonical payload checksum, calculation/allocation versions, and one of two data scopes:

- `REPORT_ONLY`
- `REPORT_WITH_CSV`

The managing director can create only report-only snapshots. A snapshot is a preview while `retainedAt` is null and its 24-hour preview deadline has not passed. Setting `retainedAt` once makes it immutable report history; no separate status field can drift from those timestamps.

`ReportExport` separately tracks PDF/CSV generation and regeneration from the same snapshot. `OrganisationDataExport` tracks standard and final-before-closure archives. Successful files require a checksum, size, content type, object key, completion time, and expiry no later than seven days.

## 11. Closure, jobs, audit, and rate limits

`OrganisationClosure` is the non-sensitive operational receipt that survives tenant-data removal. It records the requesting actor label, fresh-authentication evidence, optional MFA verification, 30-day recovery deadline, final-export evidence, live-data deletion, backup expiry, bounded exceptions, and support reference.

Deferred checks keep organisation and closure states aligned. The full state sequence is:

```text
ACTIVE
→ CLOSURE_PENDING / RECOVERY_OPEN
→ ACTIVE / REACTIVATED
or
→ LIVE_DATA_DELETED / BACKUP_RETENTION
→ FULLY_EXPIRED
```

An `EXCEPTION_ACTIVE` state must name either live-data deletion or backup expiry, include a reason and bounded deadline, and align with the corresponding organisation state.

`ScheduledJobRun` stores schedule, release, attempt, heartbeat, counts, safe errors, and optional recovery lineage. A recovery must continue the same failed schedule at the next attempt number.

`RateLimitBucket` uses a typed polymorphic scope. User buckets cover CSV validation, reports, closure confirmation, and AI; organisation buckets cover full exports, invitations, and AI. Window and expiry checks are enforced transactionally.

`AuditEvent` is append-only and always retains a safe actor label, even if a membership reference is later removed. It is intentionally independent of Sentry and platform logs.

## 12. Tenant isolation and database roles

The private schema is absent from Supabase's exposed API schemas. The companion migration creates a no-login `greenledger_runtime` group role with no schema, database, role, superuser, or RLS-bypass authority.

For each protected transaction, the server-only Data Access Layer sets these transaction-local values after verifying the Supabase identity and active membership:

```text
app.current_auth_subject
app.current_user_id
app.current_membership_id
app.current_organisation_id
```

Forced RLS restricts every tenant table by `organisation_id`. Composite foreign keys protect high-risk tenant relationships, and membership-actor triggers reject cross-organisation references. Global government factors are read-only to the runtime role.

Cross-tenant scheduled sweeps must use narrowly scoped, security-definer claim functions added with the relevant job implementation. The runtime credential must never receive `BYPASSRLS` merely to make a sweep easier.

## 13. Controlled tenant purge

The closure processor must transition the organisation to `LIVE_DATA_DELETED` before deleting tenant payload rows. Immutability triggers recognise only that explicit terminal organisation state as permission for the controlled hard-delete sequence.

Deletion order is child-first, ending with memberships and application-user minimisation. `Organisation` and `OrganisationClosure` remain as non-sensitive receipts with the name and timezone cleared. The purge transaction is idempotent and audited before live audit data is removed; the closure receipt contains the durable support reference.

## 14. Implementation gates

This candidate becomes deployable only after all of the following pass:

1. Pin compatible `prisma` and `@prisma/client` versions at or above 7.4.1 while `partialIndexes` remains a preview feature.
2. Generate the initial Prisma migration with `--create-only` and append the reviewed SQL companion.
3. Apply it to an empty local Supabase database.
4. Apply it to a representative upgraded fixture.
5. Validate every added check constraint.
6. Run pgTAP tests for RLS, cross-organisation foreign keys, actor assertions, last-operations-manager protection, immutable rows, calculation completeness, baseline locks, closure transitions, and controlled purge.
7. Run application integration tests through the restricted runtime role and Supavisor transaction pooling.
8. Confirm `anon` and `authenticated` have no `greenledger` schema access.
9. Review the generated migration for unintended index recreation while partial indexes remain a Prisma preview feature.
10. Take the required hosted-environment export before applying the migration.

Until these gates pass, the SQL companion is a reviewed migration artifact—not a claim that the production migration has been executed.
