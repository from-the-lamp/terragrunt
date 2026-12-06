# CLAUDE.md

## Commands come from the Taskfile, not from memory or docs

Run `task --list-all` before doing anything. This repo also ships a `mise.toml` pinning the CLI
tools (`terragrunt`, `opentofu`, `kubectl`, `talosctl`, `hcloud`, `jq`) the tasks expect - run
`mise trust` once per clone, then `mise install`, instead of assuming tools are on PATH or
installing them another way. Note: the pinned Terraform-compatible tool is `opentofu` (binary
`tofu`), not `terraform`.

## This is not a build-and-push repo - these commands touch real, live infrastructure

Unlike `docker-images`/`helm-charts`/`terraform-modules`, there's no VERSION/artifact-publish
convention here. `task plan` / `task apply` / `task destroy` / `task unlock` / `task migrate-state`
run `terragrunt` directly against whatever's under `clusters/`, `global/`, `services/` -
real state, real cloud/homelab resources.

`task list:changed` follows static HCL references transitively, including `root.hcl`,
repo-relative/relative config paths, and `find_in_parent_folders("cluster.hcl")` resolved from each
consuming unit. Deleted referenced configs also select their readers. Arbitrary computed HCL
paths are not evaluated; use `TARGETS="unit1 unit2"` for those. A failed diff/selector fails the
task instead of silently planning/applying nothing. `task test:changed-units` tests this offline
and runs in CI before plan/apply.

**`DIR=<path>` is required, always.** The underlying task has no default for it and runs
`terragrunt <action> --all`: leave `DIR` unset and `task apply`/`task plan`/`task destroy` recurse
over every unit in the entire repo at once - all of `clusters/`, `global/`, `services/`
simultaneously. Always scope it, e.g. `DIR=clusters/oracle-1/oracle/vcn task plan`, then
`DIR=clusters/oracle-1/oracle/vcn task apply` with the exact same `DIR`. Never run `destroy` without being
certain of the target directory, and treat `unlock`/`migrate-state` as genuinely dangerous - they
exist for real incident/bootstrap scenarios, not routine use.

## `.tasks/talos.yml` provisions the physical node - read before running anything here

`task talos:flash` writes a raw disk image to a USB device with `dd` - it has interactive
confirmation built in (retype the device path), but double-check `DEVICE=` against `lsblk`/
`diskutil list` yourself first regardless; this is the kind of command that's trivially
unrecoverable against the wrong target. `talos:config` dumps real cluster secrets into
`clusters/<cluster>/.generated/config.yaml` - never commit it. `talos:config-server` opens an unauthenticated
HTTP server on the LAN serving that file - don't leave it running longer than the boot you're doing.
