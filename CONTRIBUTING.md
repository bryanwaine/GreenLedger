# Contributing to GreenLedger

## Workflow

1. Start from the latest `main` branch.
2. Create a short-lived `feature/*` or `fix/*` branch.
3. Keep commits focused and use Conventional Commits.
4. Run the relevant local checks before opening a pull request.
5. Complete the pull-request template with acceptance criteria, test evidence, and migration notes.
6. Use squash merge after required checks pass.

Never force-push or delete `main`. A real client pilot requires independent review even when solo-development self-approval is permitted for the portfolio demo.

## Engineering rules

- React Server Components are the default. Add a client boundary only for interaction or browser APIs.
- Every external input is validated at the server boundary.
- Database access stays in approved server-only data modules.
- Tenant queries explicitly scope by organisation and re-authorise the current membership.
- Do not pass raw Prisma records to Client Components.
- Keep calculation and allocation rules pure and deterministic.
- Store date-only values as validated `YYYY-MM-DD` strings and exact decimals without JavaScript floating-point arithmetic.
- Add authorised, unauthorised, revoked, cross-organisation, and direct-endpoint tests to access-control features.
- Do not add a production dependency without reviewing maintenance, security, licence, and bundle impact.

## Public-repository hygiene

Only synthetic fixtures and screenshots are permitted. Never place real client information, environment values, signed URLs, API payloads, or credentials in code, tests, documentation, commits, issues, pull requests, or workflow artefacts.
