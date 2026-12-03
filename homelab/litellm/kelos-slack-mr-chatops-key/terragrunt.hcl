include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/_common/litellm/virtual_key.hcl"
}

# FTL-166/FTL-174 follow-up - see kelos-oneuptime-incident-key's own comment
# for the full rationale. taskbudget-slack-mr-chatops.yaml caps this flow at
# 4M input / 500K output tokens/day, same scope as renovate-major-review -
# budget/limits mirror that unit's.
inputs = {
  key_alias         = "kelos-slack-mr-chatops"
  vault_secret_path = "litellm"
  vault_property    = "kelos_slack_mr_chatops_api_key"
  max_budget        = 20
  budget_duration   = "1d"
  tpm_limit         = 50000
  rpm_limit         = 50
}
