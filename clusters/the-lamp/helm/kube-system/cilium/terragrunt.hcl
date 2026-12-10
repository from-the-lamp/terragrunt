include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/talos/helm.hcl"
}

inputs = {
  helm_chart_name    = "lamp-cilium"
  helm_chart_version = "0.1.4"
  helm_force_update  = false
  helm_values = [
    yamlencode({
      cilium = {
        MTU                  = 1450
        kubeProxyReplacement = true
        k8sServiceHost       = "localhost"
        k8sServicePort       = 7445
        socketLB = {
          hostNamespaceOnly = true
        }
        operator = {
          prometheus = {
            serviceMonitor = {
              enabled = true
            }
          }
          resources = {
            requests = {
              cpu    = "10m"
              memory = "64Mi"
            }
            limits = {
              memory = "192Mi"
            }
          }
        }
        prometheus = {
          enabled = true
          serviceMonitor = {
            enabled = true
          }
        }
        hubble = {
          tls = {
            auto = {
              method = "cronJob"
            }
          }
          metrics = {
            enabled = ["dns", "drop:labelsContext=source_namespace,source_workload,destination_namespace,destination_workload", "tcp", "flow", "icmp", "http", "port-distribution"]
            serviceMonitor = {
              enabled = true
            }
          }
          export = {
            static = {
              enabled = true
              allowList = [
                "{\"verdict\":[\"DROPPED\",\"AUDIT\",\"ERROR\"]}"
              ]
              fileMaxSizeMb  = 10
              fileMaxBackups = 5
            }
          }
        }
        resources = {
          requests = {
            cpu    = "50m"
            memory = "256Mi"
          }
          limits = {
            memory = "768Mi"
          }
        }
      }
    })
  ]
}
