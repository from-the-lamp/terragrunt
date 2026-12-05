include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/_common/talos/helm.hcl"
}

inputs = {
  helm_chart_name    = "lamp-argocd"
  helm_chart_version = "0.0.7"
  helm_values = [
    yamlencode({
      defaultClusterName = "in-cluster"
      argo-cd = {
        configs = {
          cm = {
            "admin.enabled" = true
          }
        }
        controller = {
          resources = {
            requests = { cpu = "150m", memory = "1536Mi" }
            limits   = { memory = "3072Mi" }
          }
        }
        server = {
          resources = {
            requests = { cpu = "10m", memory = "96Mi" }
            limits   = { memory = "256Mi" }
          }
        }
        repoServer = {
          resources = {
            requests = { cpu = "75m", memory = "128Mi" }
            limits   = { memory = "512Mi" }
          }
        }
        dex = {
          resources = {
            requests = { cpu = "5m", memory = "48Mi" }
            limits   = { memory = "512Mi" }
          }
        }
        applicationSet = {
          resources = {
            requests = { cpu = "15m", memory = "64Mi" }
            limits   = { memory = "128Mi" }
          }
        }
        notifications = {
          resources = {
            requests = { cpu = "5m", memory = "48Mi" }
            limits   = { memory = "96Mi" }
          }
        }
      }
    })
  ]
}
