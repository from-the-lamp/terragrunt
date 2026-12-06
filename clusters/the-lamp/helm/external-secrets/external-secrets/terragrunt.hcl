include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/talos/helm.hcl"
}

inputs = {
  helm_chart_name    = "lamp-external-secrets"
  helm_chart_version = "1.4.0"
  helm_values = [
    yamlencode({
      "external-secrets" = {
        serviceMonitor = {
          enabled = true
        }
      }
    })
  ]
}
