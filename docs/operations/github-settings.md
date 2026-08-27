# GitHub repository settings

These settings complement the version-controlled workflows. Apply them through the repository's GitHub settings after the foundation pull request has passed CI.

## Main-branch ruleset

- Target the default `main` branch.
- Require a pull request before merging.
- Require the `Quality and build`, `Local database harness`, and `End-to-end and accessibility` status checks.
- Require conversation resolution and block force pushes and branch deletion.
- Permit squash merge and delete head branches after merge.
- Solo-development self-approval is permitted for the portfolio demo; require an independent approval before any real client pilot.

## Security

- Enable private vulnerability reporting.
- Enable secret scanning and push protection.
- Enable Dependabot alerts and security updates.
- Keep the default workflow token read-only unless a job declares a narrower additional permission.

## Protected environments

Create `staging` and `demo` environments:

- Limit deployments to protected `main`.
- Require manual approval for `demo`; leave self-review prevention disabled during solo portfolio development.
- Store credentials as environment secrets, never repository secrets when only one deployment target needs them.
- Add no production or client credentials until the paid-production and independent-review gates are satisfied.

The `Release gate` workflow targets these environments but deliberately performs no deployment until the Vercel and Supabase environments are provisioned.
