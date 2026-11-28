# Not wired through _common/talos/os_upgrade.hcl - that file hardcodes
# dependency "secrets" at hetzner/talos/secrets and the cloud
# `installer` image path. Homelab is bare-metal (`metal-installer` path,
# same convention as homelab/talos/machine_config) and its schematic is
# static - reuse the already-confirmed-working schematic ID (read from
# env.hcl's nodes map, the single source of truth - not a second
# hardcoded copy) instead of re-deriving it on every plan/apply.
# Self-contained, same pattern as the other homelab/talos/* units.
include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${local.modules_url}/talos/os_upgrade?tag=1.0.0"
}

locals {
  common_settings  = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url      = local.common_settings.locals.private_modules_base_url
  environment_vars = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  talos_version    = local.environment_vars.locals.talos_version
  # NOT yet redesigned onto the nodes map (talos/os_upgrade's own module
  # still takes one node per call, not a map/for_each) - see FTL-201
  # follow-up. This unit upgrades the CURRENT live single-node cluster
  # (still running its own separate, already-applied config) while it's
  # still in single-node mode, pre-rebuild - that's "homelab-node-3" in the
  # rebuilt cluster's nodes map (env.hcl), NOT "homelab-node-1" (a
  # not-yet-racked new box, see env.hcl's bootstrap-order comment).
  node_1_ip = local.environment_vars.locals.nodes["homelab-node-3"].ip
  # Read from env.hcl's nodes["homelab-node-3"] - the single source of
  # truth for this box's schematic (amd-ucode + amdgpu, Ryzen + Radeon
  # 780M), matching homelab/talos/machine_config's install.image for the
  # same node. Re-derive via a live factory.talos.dev POST (same process
  # used when amdgpu was added) and update it in env.hcl, not here, if
  # talos_extensions ever changes further.
  talos_schematic_id = local.environment_vars.locals.nodes["homelab-node-3"].talos_schematic_id
}

dependency "secrets" {
  config_path = "${get_repo_root()}/homelab/talos/secrets"
  # "plan" deliberately excluded: consumed as real PEM material by a live
  # provisioner; a mock value would crash instead of a clean "not applied
  # yet" error.
  mock_outputs_allowed_terraform_commands = ["validate", "output", "init", "destroy"]
  mock_outputs = {
    client_configuration = {
      ca_certificate     = "fake"
      client_certificate = "fake"
      client_key         = "fake"
    }
  }
}

inputs = {
  node                 = local.node_1_ip
  installer_image      = "factory.talos.dev/metal-installer/${local.talos_schematic_id}:${local.talos_version}"
  client_configuration = dependency.secrets.outputs.client_configuration
  # kexec (the default reboot mode) silently fails to actually reboot into
  # the new image on this box - confirmed twice for v1.14.2 (talosctl
  # reported success, osImage/bootID never changed). powercycle does a
  # real hardware power cycle instead.
  reboot_mode = "powercycle"
}
