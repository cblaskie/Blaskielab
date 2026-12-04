# Compose validation

Audit baseline: 57 Compose files, 40 with sibling examples and 17 without. No tracked private .env variants were found by filename at the audit baseline; this is not a secret-history scan. Existing templates remain intact except for added missing interpolation keys in Paperless and Kapowarr.

Run `bash scripts/validate-compose.sh` from any directory using its path. It uses the sibling .env.example, isolates the process environment, checks all models, and fails on missing examples, unresolved interpolation warnings or Compose errors. Empty/comment-only skeletons are reported separately. It never starts containers.

Service env_file resolution is intentionally disabled so CI never requires Unraid files (including Komodo's absolute .env path). Check actual private runtime values and referenced files in Komodo before deployment. Example files are not production configurations.

Renovate: v44 strict validation reported a migration from boolean dependencyDashboard to an object; the deployed validator previously rejected that object. The workflow retains configuration validation but permits migration notices until the deployed version and schema can be aligned. No Renovate scheduling, grouping, approval or automerge policy changed.

Existing obsolete Compose version fields were left unchanged to avoid editing production models. Full runtime or secret-history audits are outside this change.
