include "root" {
  path = find_in_parent_folders("root.hcl")
}

locals {
  common_settings = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url     = local.common_settings.locals.private_modules_base_url
  module_dir      = "vault/secret_merge"
  module_version  = "0.1.0"
}

terraform {
  source = "${local.modules_url}/${local.module_dir}?tag=${local.module_version}"
}

dependency "token" {
  config_path                             = "${get_repo_root()}/services/argocd/grafana-reader-token"
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "output", "init", "destroy"]
  mock_outputs = {
    jwt         = "fake"
    tokens_json = "[]"
  }
}

dependency "mcp_reader_secret" {
  config_path                             = "${get_repo_root()}/services/argocd/mcp-reader-secret"
  mock_outputs_allowed_terraform_commands = ["plan", "apply", "validate", "output", "init", "destroy"]
  skip_outputs                            = true
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "vault" {
  address = "${get_env("VAULT_ADDR")}"
  token   = "${get_env("VAULT_TOKEN")}"
}
EOF
}

inputs = {
  vault_secret_path = "argocd"
  data = {
    grafana_reader_token     = dependency.token.outputs.jwt
    grafana_reader_token_ids = dependency.token.outputs.tokens_json
  }
}
