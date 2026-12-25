terraform {
  source = "${local.modules_url}/${local.module_dir}?tag=${local.module_version}"
}

locals {
  common_settings = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url     = local.common_settings.locals.private_modules_base_url
  module_dir      = "backblaze/application_key"
  module_version  = "1.0.0"
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "vault" {
  address = "${get_env("VAULT_ADDR")}"
  token   = "${get_env("VAULT_TOKEN")}"
}

data "vault_kv_secret_v2" "s3" {
  mount = "platform"
  name  = "s3"
}

locals {
  s3_secret = jsondecode(data.vault_kv_secret_v2.s3.data_json)
}

provider "b2" {
  application_key_id = try(local.s3_secret["backblaze.master.id"], local.s3_secret.backblaze.master.id)
  application_key    = try(local.s3_secret["backblaze.master.secret"], local.s3_secret.backblaze.master.secret)
}
EOF
}
