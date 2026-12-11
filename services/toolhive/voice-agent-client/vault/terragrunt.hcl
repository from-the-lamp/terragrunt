include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${local.modules_url}/${local.module_dir}?tag=${local.module_version}"
}

locals {
  common_settings = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url     = local.common_settings.locals.private_modules_base_url
  module_dir      = "vault/secrets_managed"
  module_version  = "1.2.0"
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

dependency "password" {
  config_path                             = "../password"
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "output", "init", "destroy"]
  mock_outputs = {
    password = "fake-client-secret"
  }
}

inputs = {
  path        = "platform"
  secret_path = "toolhive"
  merge       = true
  data = {
    "voice-agent" = {
      "client-secret" = dependency.password.outputs.password
    }
  }
}
