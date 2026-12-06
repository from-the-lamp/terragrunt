terraform {
  source = "${local.modules_url}/kubernetes/argocd_bootstrap?tag=1.0.0"
}

locals {
  common_settings  = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url      = local.common_settings.locals.private_modules_base_url
  environment_vars = read_terragrunt_config(find_in_parent_folders("cluster.hcl"))
  env              = local.environment_vars.locals.environment
}

dependency "cluster_access" {
  config_path                             = "${dirname(find_in_parent_folders("cluster.hcl"))}/talos/access"
  mock_outputs_allowed_terraform_commands = ["validate", "output", "init", "destroy"]
  mock_outputs = {
    kubernetes_client_configuration = {
      host               = "https://127.0.0.1:6443"
      ca_certificate     = "fake"
      client_certificate = "fake"
      client_key         = "fake"
    }
  }
}

dependency "argocd" {
  config_path                             = "${dirname(find_in_parent_folders("cluster.hcl"))}/helm/argocd/argocd"
  mock_outputs_allowed_terraform_commands = ["plan", "apply", "validate", "output", "init", "destroy"]
  skip_outputs                            = true
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "kubernetes" {
  host = "${dependency.cluster_access.outputs.kubernetes_client_configuration.host}"
  client_certificate     = <<EOT
${base64decode(dependency.cluster_access.outputs.kubernetes_client_configuration.client_certificate)}
EOT
  client_key             = <<EOT
${base64decode(dependency.cluster_access.outputs.kubernetes_client_configuration.client_key)}
EOT
  cluster_ca_certificate = <<EOT
${base64decode(dependency.cluster_access.outputs.kubernetes_client_configuration.ca_certificate)}
EOT
}
EOF
}

inputs = {
  repo_url = "https://gitlab.com/from-the-lamp/infra/argo-apps.git"
}
