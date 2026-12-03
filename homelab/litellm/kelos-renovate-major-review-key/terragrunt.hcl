include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/_common/litellm/virtual_key.hcl"
}

# FTL-166/FTL-174 follow-up - see kelos-oneuptime-incident-key's own comment
# for the full rationale (replaces this flow's share of the previously
# shared, unrestricted, budget-less kelos-key). taskbudget-renovate-major-
# review.yaml caps this advisory-only flow at 4M input / 500K output
# tokens/day (10x smaller scope than oneuptime-incident/processor - no git
# push, 300s deadline) - budget/limits here scaled down to match, same
# "placeholder pending real data" caveat.
inputs = {
  key_alias         = "kelos-renovate-major-review"
  vault_secret_path = "litellm"
  vault_property    = "kelos_renovate_major_review_api_key"
  max_budget        = 20
  budget_duration   = "1d"
  tpm_limit         = 50000
  rpm_limit         = 50
}
