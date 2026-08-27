# Dependency security review

## Prisma CLI transitive advisory

- Reviewed: 2026-08-27
- Next review: when Prisma 7 publishes a patched stable release, or by 2026-09-30
- Direct package: `prisma@7.10.0`
- Transitive package: `deepmerge-ts@7.1.5`
- Advisory: GHSA-ggr8-5vv4-36mx, stack exhaustion when merging recursive object graphs

The affected dependency is reached through the Prisma CLI configuration loader. The CLI is a development and migration tool; it is not imported by GreenLedger request-handling code, and its configuration input is a reviewed repository file rather than tenant input. The application runtime uses the generated Prisma Client and PostgreSQL adapter.

GreenLedger is pinned to Prisma 7.10.0, the currently supported Prisma 7 release. Forcing `deepmerge-ts` across its major-version boundary is not accepted because Prisma pins the affected version and an override could invalidate schema and migration tooling. Prisma 8 is a separate architectural upgrade and is not introduced implicitly.

Controls:

- Keep Prisma CLI execution limited to trusted schema and configuration files.
- Keep exact lockfile versions and matched CLI, Client, and adapter releases.
- Run the blocking production audit with development and optional peer tooling omitted.
- Let Dependabot surface the next compatible Prisma 7 release for review.
- Re-run schema validation, client generation, build, and migration rehearsals after any Prisma update.
