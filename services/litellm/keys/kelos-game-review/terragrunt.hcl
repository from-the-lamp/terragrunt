include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/litellm/virtual_key.hcl"
}

inputs = {
  key_alias         = "kelos-game-review"
  models            = ["gpt-5.6-terra"]
  vault_secret_path = "litellm"
  vault_property    = "kelos_game_review_api_key"
  max_budget        = 20
  budget_duration   = "1d"
  tpm_limit         = 600000
  rpm_limit         = 20
}
