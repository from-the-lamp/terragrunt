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
  account        = "grafana-reader"
  vault_property = "grafana_reader_token"
}
