# !!! DO NOT `terragrunt apply` THIS UNIT AGAINST THE CURRENT ENV.HCL !!!
# env.hcl's `nodes` map describes the REBUILT 3-node cluster (FTL-201), not
# today's reality. homelab-node-3's ip (192.168.8.11) is the SAME address
# the CURRENT live single-node cluster (all ~40 production apps) is running
# on right now, under its own separate, already-applied config/secrets.
# Applying this unit today would push the new cluster's machine config onto
# that live box - real production disruption, not a no-op. Only apply once
# the actual rebuild sequence (new boxes bootstrapped, data restored,
# cutover done, THEN this box wiped) has reached the point of wiping and
# joining homelab-node-3, as planned in FTL-201.
#
# Not wired through _common/talos/apply_config.hcl - that file hardcodes
# dependency "machine_config" at hetzner/talos/machine_config/controlplane,
# which doesn't apply here. Self-contained instead.
#
# This unit is for RE-applying config to already-bootstrapped nodes
# (version bumps, patch changes) - the very first config application
# happens outside Terraform: each node fetches it over the LAN from the
# router at boot (see homelab/README.md). talos_machine_bootstrap
# (homelab/talos/access) also needs the bootstrap node already configured
# and reachable, which that first-boot fetch provides.
include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  # 2.0.0: nodes = map(object({ip, machine_configuration, mode})) replaced
  # the singular node/machine_configuration/mode inputs - one call now
  # re-applies every homelab node's config, keyed by node name.
  # 2.0.1: machine_configuration wrapped in sensitive() at the point of use
  # (main.tf) instead of on the whole `nodes` variable - 2.0.0 printed every
  # node's real cluster secrets in plan/apply output in plaintext. Publish
  # (skip-if-exists tagging means re-pushing under 2.0.0 would silently do
  # nothing) and confirm 2.0.1 exists in the OCI registry before applying
  # this unit for real.
  source = "${local.modules_url}/talos/apply_config?tag=2.0.1"
}

locals {
  common_settings  = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url      = local.common_settings.locals.private_modules_base_url
  environment_vars = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  nodes            = local.environment_vars.locals.nodes
}

dependency "secrets" {
  config_path                             = "${get_repo_root()}/homelab/talos/secrets"
  mock_outputs_allowed_terraform_commands = ["validate", "output", "init", "destroy"]
  mock_outputs = {
    client_configuration = {
      ca_certificate     = "fake"
      client_certificate = "fake"
      client_key         = "fake"
    }
  }
}

dependency "machine_config" {
  config_path                             = "${get_repo_root()}/homelab/talos/machine_config"
  mock_outputs_allowed_terraform_commands = ["validate", "output", "init", "destroy"]
  mock_outputs = {
    machine_configuration = { for name, _ in local.nodes : name => "fake-config" }
  }
}

inputs = {
  client_configuration = dependency.secrets.outputs.client_configuration

  nodes = {
    for name, n in local.nodes : name => {
      ip                    = n.ip
      machine_configuration = dependency.machine_config.outputs.machine_configuration[name]
      # staged hit a known Talos 1.12+ bug (HostnameConfig vs.
      # machine.network.hostname conflict - "static hostname is already
      # set"). auto takes effect immediately instead - accepted tradeoff,
      # confirmed with the user for node-1's network move and kept as the
      # default for every node here.
      mode = "auto"
    }
  }
}
