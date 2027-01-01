include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/vault/secrets_managed.hcl"
}

dependency "bot" {
  config_path                             = ".."
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "output", "init", "destroy"]
  mock_outputs = {
    token = "fake-token-skills-reader"
  }
}

inputs = {
  path        = "platform"
  secret_path = "gitlab"
  merge       = true
  data = {
    "from-the-lamp" = {
      "skills-read" = dependency.bot.outputs.token
    }
  }
}
