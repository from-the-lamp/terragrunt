# Repository structure and conventions

This repository uses **Terragrunt** to standardize Terraform workflows and environment configuration.

## Structure

- `root.hcl` — global Terragrunt configuration
  - remote state backend configuration (GitLab Terraform State Registry)
  - shared locals (e.g., module source base URL)
- `.common/` — reusable Terragrunt building blocks (HCL snippets), grouped by provider
- `.modules/` — **git-ignored** local working copy of Terraform modules, sourced by path
  (`${get_repo_root()}/.modules/<provider>/<module>`) instead of the published
  `infra/terraform/modules` repo. Not visible in `git status`; a module living only here has no
  other home until it is moved into the published modules repo.
- `.tasks/`, `.tests/`, `.docs/`, `.docker/` — task fragments, offline tests, docs, CI tools image
- `clusters/<cluster>/` — everything that belongs to one cluster, the directory named after the
  cluster (`the-lamp`, `oracle-0`, `oracle-1`); `cluster.hcl` holds its settings
- `global/` — resources not tied to one cluster (`gitlab/`, `tailscale/acl`, `tailscale/dns`,
  tenancy-level `oracle/`)
- `services/` — configuration of running services (`litellm/keys/<consumer>`, `oneuptime/`,
  `toolhive/`)

Directory names are kebab-case; directories that are tooling rather than infrastructure start
with a dot.

## State naming

Remote state name is derived from the directory path:

- `path_relative_to_include()`
- `/` replaced with `_`

This ensures each Terragrunt directory has its own state.

## Secrets

- Secrets are not stored in git.
- Provide required values via `.env` (see `.env.example`) and environment variables.

## Running

Typical flow:

```bash
cp .env.example .env
# fill secrets in .env

task fmt
DIR=clusters/oracle-1/oracle/vcn task plan
DIR=clusters/oracle-1/oracle/vcn task apply
```
