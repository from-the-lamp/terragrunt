terraform {
  source = "${local.modules_url}/${local.module_dir}?tag=${local.module_version}"
}

locals {
  common_settings  = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url      = local.common_settings.locals.private_modules_base_url
  module_dir       = "cloudflare/tunnel"
  module_version   = "1.0.0"
  environment_vars = read_terragrunt_config(find_in_parent_folders("cluster.hcl"))
  env              = local.environment_vars.locals.environment
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "cloudflare" {}
EOF
}

inputs = {
  account_id = "4d8e4b7ec68f30bbfd757f0b484c4a5c"
}
