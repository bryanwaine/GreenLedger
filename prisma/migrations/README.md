# Prisma migrations

Reviewed migrations in this directory are the single authoritative schema history. GreenLedger uses Prisma Migrate for tables, indexes, and enums, with custom PostgreSQL SQL added to the relevant migration for row-level security, privileges, checks, and append-only audit protection.

The physical schema and companion SQL have been approved, but the initial executable migration must be generated and rehearsed against a disposable local Supabase database before it is committed.
