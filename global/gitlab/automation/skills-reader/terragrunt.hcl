include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/gitlab/group_owner_bot.hcl"
}

inputs = {
  group              = "from-the-lamp"
  bot_name           = "skills-reader"
  access_level       = "reporter"
  token_scopes       = ["read_repository"]
  rotate_before_days = 3
  expiration_days    = 10
}
