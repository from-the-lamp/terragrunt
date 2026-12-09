include "root" {
  path = find_in_parent_folders("root.hcl")
}

locals {
  common_settings = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url     = local.common_settings.locals.private_modules_base_url
  module_dir      = "argocd/account_token"
  module_version  = "0.1.0"
}

terraform {
  source = "${local.modules_url}/${local.module_dir}?tag=${local.module_version}"

  # core mode (below) rejects an explicit kubernetes{} block at the provider
  # schema level (ConflictsWith core/port_forward/port_forward_with_namespace/
  # server_addr/use_local_config) - confirmed empirically via `terragrunt plan`,
  # contradicting an earlier reading of the provider+upstream source that core
  # could take explicit creds via port_forward_with_namespace. So core relies on
  # the standard client-go kubeconfig loading rules (KUBECONFIG env /
  # ~/.kube/config) instead - pointed here at a kubeconfig file generated
  # below from cluster_access's own output, not at the sibling unit's
  # after_hook side-effect file, so this unit is self-contained.
  extra_arguments "kubeconfig_env" {
    commands = get_terraform_commands_that_need_vars()
    env_vars = {
      KUBECONFIG = "./kubeconfig.yaml"
    }
  }
}

dependency "argocd" {
  config_path                             = "${get_repo_root()}/clusters/the-lamp/helm/argocd/argocd"
  mock_outputs_allowed_terraform_commands = ["plan", "apply", "validate", "output", "init", "destroy"]
  skip_outputs                            = true
}

dependency "cluster_access" {
  config_path                             = "${get_repo_root()}/clusters/the-lamp/talos/access"
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "output", "init", "destroy"]
  mock_outputs = {
    kubeconfig_raw = "fake"
  }
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "vault" {
  address = "${get_env("VAULT_ADDR")}"
  token   = "${get_env("VAULT_TOKEN")}"
}

provider "argocd" {
  core = true
}
EOF
}

# core mode looks up argocd-cm in the kubeconfig context's default
# namespace (logrus.Fatal + process exit if absent, surfacing as "Plugin
# did not respond") - the raw kubeconfig from cluster_access has none set,
# so it falls back to "default" instead of ArgoCD's actual namespace.
# Patched in here (locals can't see `dependency`, so this has to live in
# the generate block itself) rather than by hand, so the unit stays
# self-contained.
generate "kubeconfig" {
  path      = "kubeconfig.yaml"
  if_exists = "overwrite_terragrunt"
  contents = yamlencode(merge(
    yamldecode(dependency.cluster_access.outputs.kubeconfig_raw),
    {
      contexts = [
        for c in yamldecode(dependency.cluster_access.outputs.kubeconfig_raw).contexts : merge(c, {
          context = merge(c.context, { namespace = "argocd" })
        })
      ]
    }
  ))
}

inputs = {
  account        = "argocd-mcp-reader"
  vault_property = "mcp_reader_token"
}
