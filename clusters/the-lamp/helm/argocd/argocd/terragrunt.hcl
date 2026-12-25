include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/talos/helm.hcl"
}

dependency "external_secrets" {
  config_path                             = "${get_repo_root()}/clusters/the-lamp/helm/external-secrets/external-secrets"
  mock_outputs_allowed_terraform_commands = ["plan", "apply", "validate", "output", "init", "destroy"]
  skip_outputs                            = true
}

dependency "signing_key" {
  config_path                             = "${get_repo_root()}/clusters/the-lamp/helm/argocd/signing-key"
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "output", "init", "destroy"]
  mock_outputs = {
    signing_key = "fake"
  }
}

inputs = {
  helm_chart_name    = "lamp-argocd"
  helm_chart_version = "0.0.9"
  helm_force_update  = false
  # Pins server.secretkey (the symmetric key argocd-server signs every JWT
  # with - SSO sessions and local-account API tokens alike) so it survives
  # a Secret regeneration. Applying this invalidates every currently-issued
  # token/session, including services/argocd/mcp-reader-token's - that unit
  # needs a re-apply right after this one goes live.
  helm_set_sensitive = {
    "argo-cd.configs.secret.extra.server\\.secretkey" = dependency.signing_key.outputs.signing_key
  }
  helm_values = [
    yamlencode({
      defaultClusterName = "in-cluster"
      global = {
        domain = "argocd.from-the-lamp.work"
      }
      externalSecrets = {
        name = "vault"
      }
      sso = {
        enabled    = true
        secretName = "argocd-sso-secrets"
        oauthClientID = {
          key      = "argocd"
          property = "oauth_client_id"
        }
        oauthClientSecret = {
          key      = "argocd"
          property = "oauth_client_secret"
        }
      }
      accountTokens = {
        accounts = [
          {
            name     = "argocd-mcp-reader"
            key      = "argocd"
            property = "mcp_reader_token_ids"
          },
          {
            name     = "grafana-reader"
            key      = "argocd"
            property = "grafana_reader_token_ids"
          },
        ]
      }
      externalClusters = [
        {
          name           = "prod-0-tailscale"
          tailscaleProxy = true
          server         = "https://prod-0-k8s-operator.tailscale.svc.cluster.local"
          tailnetFqdn    = "prod-0-k8s-operator.coin-cichlid.ts.net"
        },
        {
          name           = "prod-1-tailscale"
          tailscaleProxy = true
          server         = "https://prod-1-k8s-operator.tailscale.svc.cluster.local"
          tailnetFqdn    = "prod-1-k8s-operator.coin-cichlid.ts.net"
        },
      ]
      argo-cd = {
        configs = {
          cm = {
            "dex.config"                 = <<-EOT
              connectors:
                - type: gitlab
                  id: gitlab
                  name: GitLab
                  config:
                    baseURL: https://gitlab.com
                    clientID: $argocd-sso-secrets:clientId
                    clientSecret: $argocd-sso-secrets:clientSecret
                    redirectURI: https://argocd.from-the-lamp.work/api/dex/callback
                    groups:
                      - from-the-lamp
            EOT
            "accounts.grafana-reader"    = "apiKey"
            "accounts.argocd-mcp-reader" = "apiKey"
          }
          rbac = {
            "policy.csv" = <<-EOT
              g, from-the-lamp, role:admin
              p, role:grafana-reader, applications, get, */*, allow
              p, role:grafana-reader, projects, get, *, allow
              p, role:grafana-reader, clusters, get, *, allow
              g, grafana-reader, role:grafana-reader
              p, role:argocd-mcp-reader, applications, get, */*, allow
              p, role:argocd-mcp-reader, applications/logs, get, */*, allow
              p, role:argocd-mcp-reader, applications/manifests, get, */*, allow
              p, role:argocd-mcp-reader, applications, sync, */*, allow
              p, role:argocd-mcp-reader, projects, get, *, allow
              g, argocd-mcp-reader, role:argocd-mcp-reader
            EOT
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
