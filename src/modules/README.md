# Feature modules

Each module owns its domain rules, application use cases, tenant-scoped data access, and feature UI. Modules expose deliberate public interfaces and do not import another module's internals.

The intended internal layers are `domain`, `application`, `data`, and `ui`; create only the layers a feature needs.
