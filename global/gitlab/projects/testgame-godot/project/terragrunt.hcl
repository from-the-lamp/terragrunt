include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/gitlab/project.hcl"
}

dependency "group" {
  config_path                             = "../../../groups/game"
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "output", "init", "destroy"]
  mock_outputs = {
    id        = "0"
    full_path = "from-the-lamp/game"
  }
}

inputs = {
  namespace_path   = dependency.group.outputs.full_path
  name             = "testgame-godot"
  description      = "Test Godot game - from-the-lamp"
  visibility_level = "private"

  ci_config_path                        = ".gitlab-ci.yml@from-the-lamp/game/testgame-godot:main"
  only_allow_merge_if_pipeline_succeeds = true
}
