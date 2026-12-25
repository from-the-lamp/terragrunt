include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/gitlab/group_variables.hcl"
}

dependency "group" {
  config_path                             = "../../groups/game"
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "output", "init", "destroy"]
  mock_outputs = {
    id        = "0"
    full_path = "from-the-lamp/game"
  }
}

dependencies {
  paths = ["../../../backblaze/keys/game-previews-ci"]
}

inputs = {
  group             = dependency.group.outputs.full_path
  vault_secret_path = "game-previews-ci"
  variables = {
    RCLONE_CONFIG_PREVIEWS_ACCESS_KEY_ID     = "access_key_id"
    RCLONE_CONFIG_PREVIEWS_SECRET_ACCESS_KEY = "secret_access_key"
  }
}
