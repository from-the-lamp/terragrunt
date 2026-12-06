include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/litellm/virtual_key.hcl"
}

# FTL-166/FTL-174 follow-up - see kelos-oneuptime-incident-key's own comment
# for the full rationale. Backs ONLY processor's agentic claude-code-cli leg
# (KELOS_MODEL/KELOS_ANTHROPIC_API_KEY in processor/values.yaml) - its
# separate cheap classification leg (LITELLM_MODEL) keeps using
# infra/terragrunt/homelab/litellm/processor-key so one leg's spend/limits
# never get attributed to or constrained by the other. taskbudget-
# processor.yaml caps Tasks at 40M input / 2M output tokens/day, same scope
# as kelos-oneuptime-incident-key - budget/limits mirror that unit's.
inputs = {
  key_alias         = "kelos-processor"
  vault_secret_path = "litellm"
  vault_property    = "kelos_processor_api_key"
  max_budget        = 200
  budget_duration   = "1d"
  tpm_limit         = 200000
  rpm_limit         = 100
}
