# GreenLedger Technical Design v1.0

- Status: Approved baseline
- Date: 2026-08-26
- Project: GreenLedger, SME Carbon & Energy Tracker
- Initial scenario: an unnamed, entirely synthetic UK SME with one notional production site

## 1. Approved Technical Decisions

| ID    | Decision                    | Approved Baseline                                                                                                                                                                                                                      |
| ----- | --------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| TD-01 | Platform and hosting        | Free-tier-first deployment using Vercel and Supabase, with London regions retained. Free tiers are suitable for development and portfolio demo data only; paid plans are required before any real client pilot or genuine client data. |
| TD-02 | Environments                | Separate local, staging and portfolio-demo environments. Staging and free hosted environments use synthetic data only. Paid production is deferred until a real client pilot.                                                          |
| TD-03 | Application architecture    | Feature-oriented modular monolith using Next.js App Router, React Server Components by default, Server Actions for normal mutations, Route Handlers for uploads/downloads/jobs, and a server-only Data Access Layer.                   |
| TD-04 | Identity and access         | Supabase Auth for identity, application-owned memberships for roles, capability-based authorization, and three-layer tenant isolation at application, query and database-policy levels.                                                |
| TD-05 | Persistence and consistency | PostgreSQL with exact decimal storage, date-only billing values, optimistic concurrency, transactional write boundaries and reviewed Prisma migrations with custom SQL for policies and constraints.                                   |
| TD-06 | Carbon calculations         | Immutable annual UK Government emission-factor datasets, inclusive daily proration, year-specific factor splitting and versioned deterministic calculation runs.                                                                       |
| TD-07 | CSV import                  | Direct private Supabase Storage uploads, temporary validation sessions, duplicate and overlap detection, all-or-nothing commit and automatic 24-hour cleanup.                                                                          |
| TD-08 | Reports and exports         | Immutable snapshot-based previews, tagged PDF/UA generation, controlled CSV exports and seven-day retention for generated export files.                                                                                                |
| TD-09 | Recommendations and AI      | Deterministic rules are authoritative. Claude enhancement is disabled by default, minimised, rate-limited, explicitly requested and explicitly accepted before shared report use.                                                      |
| TD-10 | Lifecycle jobs and recovery | Supabase Cron invokes authenticated internal job handlers for cleanup, purge, user minimisation, closure processing and stale-operation recovery. Paid production backup capability is a pre-pilot gate.                               |
| TD-11 | Email and observability     | Resend Free through Supabase custom SMTP for auth mail, Sentry Free for scrubbed monitoring, and separate append-only application audit records.                                                                                       |
| TD-12 | Runtime quality             | Nonce-based security controls, WCAG 2.2 AA release gates, PostgreSQL-backed rate limiting and deliberately uncached protected tenant reads.                                                                                            |
| TD-13 | Testing and delivery        | Layered tests, single Prisma migration authority, public repository with protected environments, manual release approval and forward-only database rollback policy.                                                                    |
| TD-14 | Implementation standards    | Node.js 24 LTS, npm, strict TypeScript, Next.js 16, exact lockfile installs, public-repository controls, Conventional Commits and MIT licence.                                                                                         |

## 2. Architecture Overview

GreenLedger will be built as a modular monolith because the MVP is small enough for one developer to deliver without the operational cost of multiple services, while still separating domain boundaries clearly enough for later extraction.

```mermaid
flowchart TD
    U["Authenticated user"] --> N["Next.js app"]
    N --> DAL["Server-only DAL"]
    DAL --> DB["Supabase PostgreSQL"]
    N --> ST["Supabase Storage"]
    N --> PDF["PDF/CSV generation"]
    N --> AI["Optional Claude provider"]
```

The server-only DAL is the authoritative boundary for session resolution, active membership lookup, capability checks and tenant scoping. Client Components receive constrained DTOs only and never raw Prisma records.

## 3. Core Runtime Stack

| Layer                            | Choice                                                                      |
| -------------------------------- | --------------------------------------------------------------------------- |
| Frontend and application runtime | Next.js 16, React, TypeScript, Tailwind                                     |
| Hosting                          | Vercel                                                                      |
| Database                         | Supabase PostgreSQL                                                         |
| Authentication                   | Supabase Auth                                                               |
| Storage                          | Supabase Storage private buckets                                            |
| ORM and migrations               | Prisma with reviewed migrations                                             |
| Validation                       | Zod at server boundaries                                                    |
| Decimal arithmetic               | Prisma Decimal, no JavaScript floating-point calculations for domain totals |
| Email                            | Resend via Supabase custom SMTP                                             |
| Monitoring                       | Sentry with PII scrubbing and low trace sampling                            |
| Scheduled jobs                   | Supabase Cron invoking authenticated internal handlers                      |

## 4. Domain Boundaries

Initial source layout:

```text
src/
  app/
  modules/
    organisations/
    memberships/
    energy-records/
    imports/
    calculations/
    recommendations/
    reports/
    audit/
  server/
    auth/
    db/
    jobs/
    observability/
    security/
  shared/
    ui/
    validation/
    formatting/
    types/
prisma/
  migrations/
  schema.prisma
supabase/
  config.toml
  tests/
tests/
  e2e/
docs/
  adr/
```

Each feature module may contain `domain`, `application`, `data` and `ui` subfolders. Domain code remains pure where practical, especially carbon calculations and allocation logic.

## 5. Access Model

Roles live in GreenLedger `Membership` records, not Supabase JWT metadata. Every protected operation resolves:

```text
Authenticated identity
→ Active AppUser
→ Active Membership
→ Requested organisation
→ Required capability
```

Initial roles:

| Capability group            | Operations | Finance | Director |
| --------------------------- | ---------: | ------: | -------: |
| View dashboard and records  |        Yes |     Yes |      Yes |
| Create and edit energy data |        Yes |     Yes |       No |
| Check source evidence       |        Yes |      No |       No |
| Reconcile costs             |        Yes |     Yes |       No |
| Delete or restore records   |        Yes |      No |       No |
| Manage profile and team     |        Yes |      No |       No |
| View detailed audit history |        Yes |     Yes |       No |
| Generate PDF reports        |        Yes |     Yes |      Yes |
| Export underlying CSV data  |        Yes |     Yes |       No |

The database also enforces tenant isolation through organisation-scoped constraints and RLS policies.

## 6. Calculation Contract

Supplier bill dates are preserved exactly as date-only values. Calendar reporting is derived through inclusive daily proration:

```text
bill days = end date - start date + 1
allocated value = source value * segment days / total bill days
```

Cross-year bills are split at the year boundary, and each year receives that year-specific approved emission factor. Missing factors block the calculation rather than falling back silently.

Every calculation records source revision, allocation-method version, factor dataset, individual factor, method version, timestamp and status. Successful runs are immutable; recalculation is explicit, versioned and audited.

## 7. Import and Report Flow

CSV import uses direct private uploads and a temporary validation session. Validation checks file checksum, headings, template version, dates, decimals, enum values, duplicates and overlapping periods before creating any business records.

```mermaid
flowchart TD
    U["Upload CSV"] --> V["Validate rows"]
    V --> R["Review results"]
    R --> C["Commit valid rows"]
    C --> K["Create calculations"]
    K --> A["Audit batch"]
```

Reports use immutable snapshots. Preview, PDF and CSV export all render from the same snapshot so report contents remain reproducible after later edits.

## 8. Repository and Delivery Controls

The repository remains public. Environment secrets are scoped to protected GitHub environments:

| Environment | Purpose                | Controls                                                      |
| ----------- | ---------------------- | ------------------------------------------------------------- |
| Local       | Development            | Local synthetic fixtures and local Supabase                   |
| Staging     | Pre-release validation | Protected `main`, synthetic data, environment secrets         |
| Demo        | Portfolio deployment   | Manual approval, protected environment, synthetic data only   |
| Production  | Future client pilot    | Paid Supabase/Vercel plans, daily backups, independent review |

Release gates include passing CI, access-control tests, migration rehearsal, staging UAT, smoke tests, accessibility checks and dependency vulnerability review.

## 9. Initial Implementation Backlog

### Milestone 1: Repository Foundation

- Create the Next.js 16 TypeScript project.
- Add `.nvmrc`, npm engines, strict `tsconfig`, ESLint and formatting.
- Add public-repository documentation: `README.md`, `CONTRIBUTING.md`, `SECURITY.md`, `CHANGELOG.md`, issue templates, PR template and `.env.example`.
- Configure Conventional Commits and initial version `0.1.0`.
- Add GitHub Actions skeleton with minimum permissions.

### Milestone 2: Database Foundation

- Create initial Prisma schema.
- Add organisations, app users, memberships, invitations and audit events.
- Add energy records, revisions, calculation runs, allocations, factors, imports, report snapshots and lifecycle state tables.
- Add custom SQL for RLS, tenant constraints, append-only audit protection and restricted runtime privileges.
- Add local Supabase configuration and pgTAP test structure.

### Milestone 3: Authentication and Authorization

- Configure Supabase Auth SSR.
- Implement server-only session resolution.
- Implement membership lookup, active-organisation context and capability checks.
- Add DAL helpers that require authorised context.
- Add tests for authorised, unauthorised, revoked and cross-organisation access.

### Milestone 4: Energy Records and Calculations

- Implement date-only and decimal validation.
- Build pure daily-proration functions.
- Import and activate curated annual emission-factor datasets.
- Implement versioned calculation runs and active-run activation.
- Add fixed examples and property tests for allocation totals.

### Milestone 5: Imports

- Implement signed upload URL creation.
- Add streaming CSV validation.
- Store temporary row results.
- Add duplicate and overlap detection.
- Implement atomic import commit with idempotency.
- Add cleanup job for expired sessions and files.

### Milestone 6: Reports and Exports

- Implement report snapshot creation.
- Build preview DTOs from snapshots.
- Generate tagged PDF reports with page numbers.
- Generate protected CSV exports for operations and finance.
- Add seven-day export cleanup and regeneration from retained snapshots.

### Milestone 7: Recommendations

- Implement deterministic recommendation rules.
- Add optional AI configuration, fake provider and minimised payload schema.
- Add Claude provider boundary behind explicit organisation opt-in.
- Add rate limits, caching by provider fingerprint and acceptance workflow.

### Milestone 8: Operational Readiness

- Add Resend SMTP templates and local Mailpit workflow.
- Add Sentry with strict scrubbing.
- Add live and ready health routes.
- Add Supabase Cron job handlers with advisory locks.
- Add Playwright core flows, accessibility checks and release smoke tests.

## 10. Next Engineering Step

The next concrete implementation artifact should be the physical Prisma schema, because it anchors tenancy, audit, lifecycle state, calculation reproducibility and transaction boundaries. After that, the first migration can introduce RLS and pgTAP tests before feature UI work begins.
