include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/litellm/virtual_key.hcl"
}

# Break-glass only as of 2026-12-03 - no live Workspace/TaskSpawner/processor
# wiring references kelos_api_key any more, each flow now has its own
# dedicated key (kelos-oneuptime-incident-key, kelos-renovate-major-review-
# key, kelos-slack-mr-chatops-key, kelos-processor-key), each with its own
# max_budget/tpm_limit/rpm_limit instead of this key's deliberate lack of
# any. Kept around (still unrestricted, still no budget) only as a manual
# fallback credential if every per-flow key needs bypassing at once - not a
# pattern to copy for a new consumer or a new Kelos flow.
inputs = {
  key_alias         = "kelos"
  vault_secret_path = "litellm"
  vault_property    = "kelos_api_key"
}
