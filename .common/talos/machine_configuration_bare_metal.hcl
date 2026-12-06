# Bare-metal counterpart to machine_configuration.hcl (that one's
# config_patches assume hcloud-cloud-controller-manager and a shared private
# network CIDR - neither exists here). Unlike the Hetzner version, this
# deliberately does NOT set config_patches itself: Hetzner's nodes all get
# an identical patch because each node's own IP/hostname comes from DHCP +
# Hetzner's metadata service at boot, but homelab nodes use static network
# config baked directly into the machine config - that's inherently
# per-node, so homelab/talos/machine_config/terragrunt.hcl (one unit,
# iterating cluster.hcl's `nodes` map via for_each) supplies each node's own
# config_patches instead of sharing one here.
terraform {
  # 2.0.0: nodes = map(object({machine_type, config_patches})) replaced the
  # singular machine_type/config_patches inputs - one call now renders every
  # homelab node's config, keyed by node name (see homelab/talos/machine_config).
  # Published and confirmed live in the OCI registry (GitLab CI pipeline
  # 3124997138, 2026-11-27).
  source = "${local.modules_url}/talos/machine_configuration?tag=2.0.0"
}

locals {
  common_settings    = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url        = local.common_settings.locals.private_modules_base_url
  environment_vars   = read_terragrunt_config(find_in_parent_folders("cluster.hcl"))
  cluster_name       = local.environment_vars.locals.cluster_name
  talos_version      = local.environment_vars.locals.talos_version
  kubernetes_version = local.environment_vars.locals.kubernetes_version
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "talos" {}
EOF
}

inputs = {
  cluster_name       = local.cluster_name
  talos_version      = local.talos_version
  kubernetes_version = local.kubernetes_version
}
