include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/gitlab/webhook.hcl"
}

# Second, separate project webhook (GitLab supports several per project),
# alongside ../webhook - that one still carries pipeline_events only. This
# one sends Merge Request events straight to Kelos's own generic webhook
# TaskSpawner (argo-apps' apps/homelab/platform/kelos/templates/
# taskspawner-renovate-major-review.yaml), replacing the custom
# ingest-gitlab/processor advisory-review path for Renovate major bumps.
dependency "project" {
  config_path                             = "../project"
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "output", "init", "destroy"]
  mock_outputs = {
    id                  = "0"
    path_with_namespace = "from-the-lamp/infra/docker-images"
  }
}

inputs = {
  project = dependency.project.outputs.path_with_namespace
  # Kelos's generic webhook endpoint verifies no token/HMAC itself - auth
  # is Istio's ext_authz gate instead (webhook-shared-secret provider, see
  # apps/homelab/platform/istio-system's values.yaml and the
  # kelos-webhook-ext-authz AuthorizationPolicy there), which checks the
  # X-Gitlab-Token this webhook already sends (vault_property below)
  # before the request ever reaches Kelos. Must match the TaskSpawner's
  # when.webhook.source in argo-apps' kelos/templates/
  # taskspawner-renovate-major-review.yaml exactly.
  url = "https://kelos-webhook.from-the-lamp.com/webhook/gitlab-mr-major"
  # Kelos's generic webhook endpoint does not verify this token at all (see
  # lamp-kelos's own README: "currently unauthenticated"), but the module
  # always reads one from Vault to configure gitlab_project_hook.token -
  # reusing ../webhook's own secret avoids provisioning a second, equally
  # unused one.
  vault_secret_path     = "gitlab"
  vault_property        = "from-the-lamp.webhook_secret"
  pipeline_events       = false
  merge_requests_events = true
}
