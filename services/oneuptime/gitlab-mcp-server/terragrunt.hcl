include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${get_repo_root()}/.modules/oneuptime/external_mcp_server"
}

locals {
  common_settings = read_terragrunt_config("${get_repo_root()}/root.hcl")
  modules_url     = local.common_settings.locals.private_modules_base_url
  module_dir      = "oneuptime/external_mcp_server"
  module_version  = "0.2.0"
}

include "oneuptime_provider" {
  path = "${get_repo_root()}/.common/oneuptime/provider.hcl"
}

inputs = {
  name        = "from-the-lamp platform tools (read-only)"
  description = "Read-only tools for the homelab cluster: Kubernetes objects, events and pod logs, VictoriaMetrics metrics and Loki logs through Grafana, Argo CD application state, GitLab repository contents."

  # FTL-270: no more static Dex client-credentials - OneUptime talks to a dedicated
  # Envoy credential-injector proxy (apps/the-lamp/platform/oneuptime's mcpProxy) that
  # injects its own ServiceAccount-token-derived bearer token before forwarding to the
  # Toolhive vMCP, so OneUptime itself needs no auth at all on this hop.
  url       = "http://oneuptime-mcp-proxy.oneuptime.svc.cluster.local:4484/mcp"
  auth_type = "None"
}
