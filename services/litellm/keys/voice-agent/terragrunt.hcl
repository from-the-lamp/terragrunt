include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/litellm/virtual_key.hcl"
}

inputs = {
  key_alias         = "voice-agent"
  vault_secret_path = "litellm"
  vault_property    = "voice_agent_api_key"
  models            = ["gemma-4-26b-a4b-it", "openai/gpt-oss-120b"]
  max_budget        = 20
  budget_duration   = "30d"
}
