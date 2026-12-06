# For a FUTURE second OneUptime project. Adds a second, aliased "oneuptime"
# provider authenticated with the master API key (platform/oneuptime's
# master-api-key property, written by lamp-oneuptime's
# templates/master-key-bootstrap.yaml Job) - the credential OneUptime's own
# API requires to create a brand-new project, unlike provider.hcl's
# project-scoped api-key. Not included by any unit today: adding
# `resource "oneuptime_project"` against provider.hcl's existing, unaliased
# provider would create a DUPLICATE of the one real project already imported
# by homelab/oneuptime/project-settings, not adopt it. A future unit for a
# genuinely new project includes both this file and provider.hcl (for the
# shared "vault" provider config) and references:
#   resource "oneuptime_project" "new" {
#     provider = oneuptime.master
#     ...
#   }
generate "provider_master" {
  path      = "master_provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
data "vault_kv_secret_v2" "oneuptime_master_creds" {
  mount = "platform"
  name  = "oneuptime"
}

provider "oneuptime" {
  alias         = "master"
  oneuptime_url = "https://oneuptime.from-the-lamp.work"
  api_key       = data.vault_kv_secret_v2.oneuptime_master_creds.data["master-api-key"]
}
EOF
}
