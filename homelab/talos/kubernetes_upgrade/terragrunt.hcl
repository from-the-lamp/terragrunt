# Not wired through _common/talos/kubernetes_upgrade.hcl - that file's
# dependency "node_1" points at hetzner/hetzner/nodes/node-1, which
# doesn't exist here. Self-contained, same as the other homelab/talos/*
# units.
include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${local.modules_url}/talos/kubernetes_upgrade?tag=1.0.0"
}

locals {
  common_settings    = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url        = local.common_settings.locals.private_modules_base_url
  environment_vars   = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  kubernetes_version = local.environment_vars.locals.kubernetes_version
  # NOT yet redesigned onto the nodes map (talos/kubernetes_upgrade's own
  # module still takes one node per call, not a map/for_each) - see FTL-201
  # follow-up. This unit upgrades the CURRENT live single-node cluster
  # (still running its own separate, already-applied config) while it's
  # still in single-node mode, pre-rebuild - that's "homelab-node-3" in the
  # rebuilt cluster's nodes map (env.hcl), NOT "homelab-node-1" (a
  # not-yet-racked new box, see env.hcl's bootstrap-order comment).
  node_1_ip = local.environment_vars.locals.nodes["homelab-node-3"].ip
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
  kubernetes_version   = local.kubernetes_version
  client_configuration = dependency.secrets.outputs.client_configuration
}
