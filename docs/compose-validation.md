# Compose validation

Audit baseline: 57 Compose files, 40 with sibling examples and 17 without. No tracked private .env variants were found by filename at the audit baseline; this is not a secret-history scan. Existing templates remain intact except for added missing interpolation keys in Paperless and Kapowarr.

Run `bash scripts/validate-compose.sh` from any directory using its path. It uses the sibling .env.example, isolates the process environment, checks all models, and fails on missing examples, unresolved interpolation warnings or Compose errors. Empty/comment-only skeletons are reported separately. It never starts containers.

Service env_file resolution is intentionally disabled so CI never requires Unraid files (including Komodo's absolute .env path). Check actual private runtime values and referenced files in Komodo before deployment. Example files are not production configurations.

Renovate: the config validator and self-hosted GitHub Action use Renovate 45. Strict validation checks for invalid syntax and outstanding config migrations. Keep the validator major aligned with the runner when updating it. The Dependency Dashboard uses the object-form `dependencyDashboard.enabled`. Non-major infrastructure, identity and persistent data updates have individual dependency PRs rather than a single shared group, still requiring manual dashboard approval and manual merge. Major upgrades remain separately approval-gated. Routine and noncritical digest grouping, schedules and rate limits are unchanged.

Existing obsolete Compose version fields were left unchanged to avoid editing production models. Full runtime or secret-history audits are outside this change.
