# GreenLedger

GreenLedger is an open-source portfolio project for auditable UK energy and carbon reporting. It is designed to preserve supplier values, explain every derived allocation, and reproduce historical reports from immutable calculation inputs.

The repository currently contains milestone **M0: Engineering foundation**. It does not contain production tenant data or a production-ready release.

## Technology baseline

- Node.js 24 LTS and npm
- Next.js 16 App Router with React Server Components by default
- Strict TypeScript
- PostgreSQL and Supabase for the managed platform boundary
- Prisma 7 for the reviewed schema and migration history
- Vitest, Testing Library, Playwright, axe, and pgTAP

Exact package versions are recorded in `package-lock.json`. Third-party GitHub Actions are pinned to immutable commit SHAs.

## Local setup

Prerequisites:

- Node.js version from `.nvmrc`
- npm 11.9.0
- Docker Desktop or another Docker-compatible runtime for local Supabase

Install and check the application:

```bash
npm ci
cp .env.example .env.local
npm run prisma:generate
npm run dev
```

Replace every placeholder in `.env.local` with values returned by the local Supabase stack. Never commit an environment file.

Start the local platform, including PostgreSQL, Auth, Storage, Studio, and Mailpit:

```bash
npm run supabase:start
npm run supabase:status
```

Stop it with `npm run supabase:stop`.

## Quality checks

```bash
npm run format:check
npm run lint
npm run typecheck
npm run test:coverage
npm run prisma:validate
npm run build
npm run test:e2e
npm run db:test
```

## Architecture and decisions

The codebase is a feature-oriented modular monolith. Application routes live in `src/app`; domain features live in `src/modules`; server-only cross-cutting adapters live in `src/server`; and narrowly reusable code lives in `src/shared`.

Approved design artefacts are in `docs/`, including the technical design, physical schema, initial migration plan, and implementation backlog. Architecture Decision Records are in `docs/adr/`.

## Data and security notice

Use synthetic fixtures only. Do not commit real bills, names, addresses, email addresses, supplier accounts, meter identifiers, report exports, screenshots containing client data, tokens, or credentials.

See [SECURITY.md](SECURITY.md) for private vulnerability reporting and [CONTRIBUTING.md](CONTRIBUTING.md) for the development workflow.

## Licence

GreenLedger is available under the [MIT Licence](LICENSE).
