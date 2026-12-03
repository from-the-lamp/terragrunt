include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/_common/litellm/virtual_key.hcl"
}

# FTL-166/FTL-174 follow-up: replaces this flow's share of the previously
# shared, unrestricted, budget-less kelos-key (taskspawner-alertmanager.yaml's
# own history concluded a dedicated key per flow was the correct fix, but
# never built it). taskbudget-oneuptime-incident.yaml already caps this
# flow's Tasks at 40M input / 2M output tokens/day - max_budget/budget_duration
# here mirror that same 1d cadence as a second, dollar-denominated backstop,
# not a replacement for it. The $ figure is a placeholder scaled off the same
# token ceiling, same honesty as taskbudget-processor.yaml's own "initial
# guess, not data" - revisit once litellm-spend.yaml has real per-key numbers.
# tpm_limit is the one backstop that actually trips fast: the 2026-11-14
# runaway burned ~525k input tokens/min for 12m45s before the daily
# TaskBudget could possibly catch it - 200000 tpm here would 429 it inside
# its first minute instead.
inputs = {
  key_alias         = "kelos-oneuptime-incident"
  vault_secret_path = "litellm"
  vault_property    = "kelos_oneuptime_incident_api_key"
  max_budget        = 200
  budget_duration   = "1d"
  tpm_limit         = 200000
  rpm_limit         = 100
}
