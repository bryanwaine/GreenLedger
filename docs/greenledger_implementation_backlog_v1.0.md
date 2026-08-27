# GreenLedger Implementation Backlog v1.0

- Status: Prioritised implementation baseline
- Date: 2026-08-26
- Scope: Approved MVP, TD-01 through TD-14, and PS-01 through PS-10

## 1. Delivery strategy

Build vertical slices on top of a security-first database foundation. Each milestone must leave `main` deployable and demonstrate one complete user outcome through the restricted runtime role.

Priority meanings:

- **P0** — required for the MVP or its security/reproducibility boundary.
- **P1** — required before portfolio pilot completion but may follow the critical path.
- **P2** — valuable hardening or polish that cannot displace a P0 release gate.

## 2. Milestones

| Milestone                  | Outcome                                                                  | Exit evidence                                       |
| -------------------------- | ------------------------------------------------------------------------ | --------------------------------------------------- |
| M0 — Foundation            | Public repository and local stack are reproducible                       | Clean clone passes checks and starts locally        |
| M1 — Trust boundary        | Schema, RLS, identity, roles, and invitations work end to end            | Two-tenant pgTAP and E2E access tests pass          |
| M2 — Carbon ledger         | Energy records and deterministic calculations are usable                 | Fixed calculation fixtures and active-run flow pass |
| M3 — Operational workflow  | Imports, baselines, anomalies, and rules work                            | Operations and finance workflows pass               |
| M4 — Reporting             | Snapshot previews, PDFs, CSVs, and optional AI work                      | Role-specific report E2E tests pass                 |
| M5 — Lifecycle and release | Retention, closure, monitoring, accessibility, and deployment are proven | Staging UAT and release checklist pass              |

## 3. Prioritised backlog

### M0 — Foundation

| ID     | Pri | Work item                                                                                                                        | Depends on     | Acceptance criteria                                                                                                        |
| ------ | --: | -------------------------------------------------------------------------------------------------------------------------------- | -------------- | -------------------------------------------------------------------------------------------------------------------------- |
| GL-001 |  P0 | Scaffold Next.js 16 modular monolith with Node 24, strict TypeScript, npm lockfile, ESLint, Prettier, and server-only boundaries | —              | Clean install, typecheck, lint, test, and production build pass                                                            |
| GL-002 |  P0 | Add public-repository controls and documentation                                                                                 | GL-001         | README, CONTRIBUTING, SECURITY, MIT licence, changelog, templates, CODEOWNERS/checklist, and safe `.env.example` committed |
| GL-003 |  P0 | Configure local Supabase and Mailpit                                                                                             | GL-001         | One command starts Postgres, Auth, Storage, and local mail with synthetic-only defaults                                    |
| GL-004 |  P0 | Add Prisma 7.4.1+ exact dependencies and generated-client output                                                                 | GL-001         | `prisma format`, `validate`, `generate`, and build pass from a clean clone                                                 |
| GL-005 |  P0 | Establish unit, integration, pgTAP, Playwright, and axe harnesses                                                                | GL-001, GL-003 | One passing smoke test exists in every layer; CI uploads Playwright failure artifacts                                      |
| GL-006 |  P0 | Create protected GitHub workflows and environments                                                                               | GL-002, GL-005 | PR checks required; `staging` and `demo` secrets are environment-scoped; demo requires manual approval                     |

### M1 — Trust boundary

| ID     | Pri | Work item                                                                                                        | Depends on     | Acceptance criteria                                                                                                             |
| ------ | --: | ---------------------------------------------------------------------------------------------------------------- | -------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| GL-010 |  P0 | Generate and review the initial Prisma migration                                                                 | GL-003, GL-004 | Generated DDL and migration companion are combined; checksum and review notes committed                                         |
| GL-011 |  P0 | Implement database checks, deferred triggers, immutable history, grants, and forced RLS                          | GL-010         | Empty and representative-upgrade rehearsals pass; all `001`–`090` pgTAP suites have initial coverage                            |
| GL-012 |  P0 | Build Prisma PostgreSQL adapter and transaction-context helper                                                   | GL-011         | Runtime uses pooled `DATABASE_URL`; migrations use `DIRECT_URL`; tenant settings are transaction-local and cleared after commit |
| GL-013 |  P0 | Implement Supabase SSR session verification and `AppUser` resolution                                             | GL-012         | Spoofed, absent, expired, and valid sessions produce stable safe outcomes; no token is logged                                   |
| GL-014 |  P0 | Implement server-only authorisation context and named capabilities                                               | GL-013         | Every protected use case proves authorised, unauthorised, revoked, cross-tenant, and direct-endpoint cases                      |
| GL-015 |  P0 | Implement invitation issuance, acceptance, expiry, revocation, and reactivation                                  | GL-014         | Tokens are hashed, acceptance email matches, membership activation is atomic, and last-OM protection passes                     |
| GL-016 |  P0 | Build organisation, business-profile, and team-management UI                                                     | GL-015         | OM can manage profile/team; FM and MD see only permitted read-only surfaces; accessibility checks pass                          |
| GL-017 |  P1 | Add TOTP MFA enrolment/status UX and admin gate                                                                  | GL-013, GL-016 | MFA remains optional for pilot, but multi-organisation OM activation is blocked until enrolled                                  |
| GL-018 |  P0 | Add safe correlation IDs, error contracts, security headers, CSP, Origin/CSRF checks, and environment validation | GL-001, GL-013 | Security integration tests pass and no sensitive value appears in error responses or logs                                       |

### M2 — Carbon ledger

| ID     | Pri | Work item                                                                                    | Depends on             | Acceptance criteria                                                                                                    |
| ------ | --: | -------------------------------------------------------------------------------------------- | ---------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| GL-020 |  P0 | Implement pure date-only inclusive daily-proration library                                   | GL-005                 | One month, two months, year boundary, leap day, one day, fractional residual, and negative-cost fixtures pass          |
| GL-021 |  P0 | Implement pure decimal emissions calculator                                                  | GL-020                 | Gas/electric scope rules, missing factor block, exact factor year, and repeatability fixtures pass                     |
| GL-022 |  P0 | Build reviewed UK Government factor import script                                            | GL-011, GL-021         | Script validates selected rows, computes source SHA-256, produces review summary, and cannot mutate activated datasets |
| GL-023 |  P0 | Seed and activate synthetic development factor fixtures                                      | GL-022                 | Local calculations run without external access; fixture provenance is visibly synthetic                                |
| GL-024 |  P0 | Implement energy-record create/edit use cases with immutable revisions                       | GL-014, GL-020         | Record, revision, cost breakdown, audit event, and version increment commit atomically                                 |
| GL-025 |  P0 | Implement duplicate, probable-duplicate, overlap, credit, relationship, and validation rules | GL-024                 | Approved classifications and direct endpoint rejection tests pass                                                      |
| GL-026 |  P0 | Implement source checking and cost reconciliation workflows                                  | GL-024                 | Role permissions, actor/timestamp pairs, evidence requirement, optimistic conflict, and audit tests pass               |
| GL-027 |  P0 | Implement calculation-run orchestration and activation                                       | GL-021, GL-023, GL-024 | Only a fully successful current-revision run becomes active; failure preserves the prior active result                 |
| GL-028 |  P0 | Build energy-record list/detail/edit UI with pagination                                      | GL-025, GL-026, GL-027 | Default 25/max 100 pagination, accessible forms, stale-version handling, and role views pass                           |
| GL-029 |  P0 | Implement 90-day soft delete and restore                                                     | GL-024, GL-028         | OM can delete/restore; other roles cannot; pre-delete state and purge date are correct                                 |
| GL-030 |  P1 | Add calculation provenance and methodology UI                                                | GL-027                 | Users can inspect source revision, allocation method, factor dataset/year/value/scope, and blocked reason              |

### M3 — Operational workflow and insights

| ID     | Pri | Work item                                                             | Depends on                     | Acceptance criteria                                                                                                         |
| ------ | --: | --------------------------------------------------------------------- | ------------------------------ | --------------------------------------------------------------------------------------------------------------------------- |
| GL-040 |  P0 | Publish versioned CSV template and field documentation                | GL-025                         | UTF-8 template contains stable headings, ISO dates, units, examples, and no real data                                       |
| GL-041 |  P0 | Implement signed direct upload and 2 MB boundary                      | GL-014, GL-040                 | Only OM can upload; object names are generated; overwrite, MIME trust, and oversize attempts fail                           |
| GL-042 |  P0 | Implement streaming validation session and correction report          | GL-025, GL-041                 | 2,000 rows validate under target; five classifications, formula neutralisation, and safe errors are reviewable              |
| GL-043 |  P0 | Implement all-or-nothing import commit                                | GL-027, GL-042                 | Reauthorisation, checksum, conflicts, records, revisions, calculations, batch, and audit commit atomically and idempotently |
| GL-044 |  P0 | Build import review/cancel/status UI                                  | GL-042, GL-043                 | Keyboard-accessible review shows counts and row issues without exposing expired content                                     |
| GL-045 |  P0 | Implement baseline readiness, proposal, activation, and supersession  | GL-027                         | Exact allocations/factors lock; one active and one open candidate per organisation; immutable-history tests pass            |
| GL-046 |  P0 | Implement anomaly engine                                              | GL-027                         | Prior-year/median-of-three comparison, 20% threshold, high/limited confidence, fingerprint reuse, and supersession pass     |
| GL-047 |  P0 | Implement anomaly acknowledgement and append-only investigation notes | GL-046                         | OM can act; correction references prior note; FM/MD permissions match capability matrix                                     |
| GL-048 |  P0 | Implement deterministic recommendation engine and versioned sets      | GL-046                         | Rules store IDs, facts, priority, limitations, version, fingerprint, and one active set per period                          |
| GL-049 |  P0 | Build dashboard aggregations and accessible charts                    | GL-027, GL-045, GL-046, GL-048 | Role-safe DTOs, tables/narratives for charts, no N+1 queries, and p95 target rehearsal pass                                 |

### M4 — Reporting and optional AI

| ID     | Pri | Work item                                                             | Depends on             | Acceptance criteria                                                                                                               |
| ------ | --: | --------------------------------------------------------------------- | ---------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| GL-050 |  P0 | Implement immutable report-snapshot transaction                       | GL-045, GL-048, GL-049 | Preview and export use one canonical payload/checksum; REPORT_WITH_CSV is denied to MD                                            |
| GL-051 |  P0 | Build on-screen report preview                                        | GL-050                 | Preview renders from snapshot only, discloses quality/method/factors/estimates, and expires after 24 hours if unused              |
| GL-052 |  P0 | Implement tagged PDF/UA generation                                    | GL-050                 | Selectable text, metadata, headings, reading order, page numbers, charts plus tables/narratives, and automated/manual checks pass |
| GL-053 |  P0 | Implement underlying CSV export                                       | GL-050                 | OM/FM only; BOM, ISO dates, exact decimal strings, documented columns, stable order, and formula protection pass                  |
| GL-054 |  P0 | Implement report export lifecycle and regeneration                    | GL-052, GL-053         | Idempotent status machine, private object, checksum, seven-day expiry, cleanup pending, and same-snapshot regeneration pass       |
| GL-055 |  P0 | Implement organisation archive export                                 | GL-014, GL-050         | OM only; standard/final scope, documented format version, private expiry, and rate limit pass                                     |
| GL-056 |  P1 | Implement organisation AI opt-in disclosure and settings              | GL-016, GL-048         | Disabled by default; only OM enables/disables; provider review version and audit evidence persist                                 |
| GL-057 |  P1 | Implement fake and Anthropic structured-output providers              | GL-048, GL-056         | Fake is deterministic/default; real payload is minimised; model/prompt/schema pinned; no tools/browsing/files                     |
| GL-058 |  P1 | Implement AI request, validation, reuse, limits, and failure handling | GL-057                 | One request per set, no automatic paid retry, user and organisation buckets, safe failures, and token limits pass                 |
| GL-059 |  P1 | Implement enhancement review and report inclusion                     | GL-058                 | OM/FM may accept/dismiss; MD cannot persist; only accepted valid output is eligible for shared reports                            |

### M5 — Lifecycle, operations, and release

| ID     | Pri | Work item                                                                                                 | Depends on                                     | Acceptance criteria                                                                                                                  |
| ------ | --: | --------------------------------------------------------------------------------------------------------- | ---------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| GL-060 |  P0 | Implement scheduled-job authentication, advisory lock, heartbeat, idempotency, and claim-function pattern | GL-011, GL-018                                 | Concurrent invocations do not overlap; stale run recovery lineage and safe counts are recorded                                       |
| GL-061 |  P0 | Implement import and export cleanup jobs                                                                  | GL-043, GL-054, GL-060                         | Expired objects/rows delete within lifecycle target; failure becomes cleanup pending and retries safely                              |
| GL-062 |  P0 | Implement energy-record purge and user minimisation jobs                                                  | GL-029, GL-060                                 | 90-day purge and 30-day no-membership anonymisation pass; other organisation access is preserved                                     |
| GL-063 |  P0 | Implement closure confirmation and recovery area                                                          | GL-017, GL-055                                 | Fresh auth, optional enrolled MFA, phrase/name confirmation, final-export offer, normal-activity block, and 30-day reactivation pass |
| GL-064 |  P0 | Implement live-data purge, backup-retention, exceptions, and final receipt                                | GL-060, GL-063                                 | State alignment, child-first purge, 35-day maximum, bounded exceptions, idempotency, and no post-delete reactivation pass            |
| GL-065 |  P0 | Configure Resend custom SMTP and auth templates                                                           | GL-003, GL-013                                 | Verified domain configuration, redirect allowlists, accessible HTML/text templates, and no tokens in logs                            |
| GL-066 |  P0 | Configure Sentry privacy-safe monitoring and health endpoints                                             | GL-018, GL-060                                 | PII/body scrubbing, replay disabled, low trace sampling, uptime/cron alert, and safe live/ready responses pass                       |
| GL-067 |  P0 | Complete WCAG 2.2 AA core-flow verification                                                               | GL-016, GL-028, GL-044, GL-049, GL-051, GL-063 | Axe has no critical issue; manual keyboard, zoom, reduced motion, and screen-reader checks have no blocker                           |
| GL-068 |  P0 | Complete security test and threat-model review                                                            | GL-064, GL-066                                 | Tenant bypass, CSRF, CSP, injection, signed URL, file, rate-limit, secret, and dependency gates pass                                 |
| GL-069 |  P0 | Complete performance test and query review                                                                | GL-049, GL-054, GL-064                         | Dashboard/read/mutation/report/import targets pass with documented dataset and no N+1 query                                          |
| GL-070 |  P0 | Rehearse staging migration, backup, restore, and rollback                                                 | GL-010, GL-064, GL-066                         | Empty/upgrade migrations, isolated restore, closure sweep, secret recreation, smoke, RPO/RTO evidence pass                           |
| GL-071 |  P0 | Run role-based staging UAT                                                                                | GL-067, GL-068, GL-069, GL-070                 | Approved OM, FM, and MD scenarios pass with synthetic realistic data and signed evidence                                             |
| GL-072 |  P0 | Execute manual demo release                                                                               | GL-071                                         | Exact approved commit, protected environment approval, pre-change export, smoke tests, `0.1.0` tag, and release notes complete       |
| GL-073 |  P2 | Portfolio polish and architecture narrative                                                               | GL-072                                         | Synthetic screenshots, ADR index, methodology explanation, accessibility statement, and known limitations are public-safe            |

## 4. Critical path

```text
GL-001 → GL-003/004/005 → GL-010/011/012 → GL-013/014
→ GL-020/021/024/027 → GL-045/046/048/049 → GL-050/052/053/054
→ GL-060/063/064 → GL-067/068/069/070/071 → GL-072
```

Imports branch from GL-024/027 and must rejoin before UAT. AI is P1 and may remain fake/disabled in the hosted demo without blocking the deterministic MVP.

## 5. Definition of ready

A backlog item may start when:

- Its approved requirement and decision references are linked.
- Dependencies are complete or explicitly mocked.
- User role and capability are known.
- External data and fixtures are synthetic or approved.
- Security, accessibility, retention, and audit implications are written into acceptance criteria.
- Any schema change includes migration and rollback notes.

## 6. Definition of done

An item is done only when:

- Acceptance criteria pass through the real server boundary.
- Authorised, unauthorised, revoked, cross-organisation, and direct-endpoint cases exist where access control applies.
- Unit/integration/E2E/pgTAP coverage is added at the appropriate layer.
- Accessibility checks cover the changed interaction.
- Logs and telemetry contain no prohibited data.
- Idempotency, concurrency, and failure behaviour are tested where applicable.
- Documentation, ADRs, CSV/PDF contracts, and environment examples are updated.
- Formatting, lint, typecheck, Prisma validation, tests, build, and dependency checks pass.
- Migration and rollback evidence is attached when the database changes.

## 7. Pilot gates outside implementation

The following remain mandatory before real client data is accepted:

- Supabase upgrade with daily backups.
- Isolated restore test proving 24-hour RPO and eight-business-hour RTO.
- Independent code and release review.
- Production-grade protected environment approval.
- Verified email domain and final data-processing notices.
- Anthropic contract, retention, processing-location, client, and spend approval if real AI is enabled.
- No real client information in repository history, issues, fixtures, screenshots, telemetry, or demo data.
