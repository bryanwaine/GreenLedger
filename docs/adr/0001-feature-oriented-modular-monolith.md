# ADR-0001: Feature-oriented modular monolith

- Status: Accepted
- Date: 2026-08-27

## Context

GreenLedger must remain manageable for one developer while enforcing tenant isolation, reproducible calculations, narrow client data contracts, and clear extraction boundaries for future background workloads.

## Decision

Use a Next.js feature-oriented modular monolith. React Server Components are the default. Normal form mutations use Server Actions; uploads, downloads, reports, health checks, and scheduled callbacks use Route Handlers. A server-only Data Access Layer owns session, membership, capability, and organisation checks and returns constrained DTOs. Pure TypeScript functions own carbon calculations and allocation rules.

## Consequences

Feature modules can evolve independently without the operational cost of a separate backend. Database and authorization boundaries remain auditable. A workload such as report generation or import processing can be extracted later when measured demand justifies it.
