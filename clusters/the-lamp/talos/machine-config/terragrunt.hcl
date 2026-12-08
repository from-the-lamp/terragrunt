include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/.common/talos/machine_configuration_bare_metal.hcl"
}

locals {
  environment_vars  = read_terragrunt_config(find_in_parent_folders("cluster.hcl"))
  lan_subnet        = local.environment_vars.locals.lan_subnet
  lan_gateway       = local.environment_vars.locals.lan_gateway
  pod_subnets       = local.environment_vars.locals.pod_subnets
  service_subnets   = local.environment_vars.locals.service_subnets
  talos_version     = local.environment_vars.locals.talos_version
  control_plane_vip = local.environment_vars.locals.control_plane_vip
  nodes             = local.environment_vars.locals.nodes

  # One shared config_patches template, stamped out per node below from
  # cluster.hcl's `nodes` map - this replaces copy-pasting a whole
  # terragrunt.hcl per node (see homelab/README.md's old "Adding node-2/3/4
  # later" section, now superseded). Add a node by adding one entry to
  # cluster.hcl's `nodes` map - nothing in this file changes.
  node_patches = {
    for name, n in local.nodes : name => [
      yamlencode({
        machine = {
          network = {
            # Explicit dhcp=false: without it, DHCP stayed active alongside
            # this static address, so the node ended up with a SECOND,
            # DHCP-assigned IP competing as its "current" address, and
            # DHCP-supplied resolvers (100.100.1.1/100.100.0.1 - Tailscale's
            # reserved MagicDNS IPs, presumably pushed by the home router
            # itself acting as a Tailscale subnet router) instead of real
            # DNS - every lookup (image pulls, NTP, discovery.talos.dev)
            # failed with "server misbehaving", which blocked the etcd
            # image pull and left kubelet/etcd stuck in Preparing waiting
            # on CRI. Nameservers are set in the ResolverConfig document
            # below.
            interfaces = [
              {
                interface = n.interface
                dhcp      = false
                addresses = ["${n.ip}/24"]
                # VIP floats to whichever control-plane node is currently
                # healthy - cluster_endpoint (below, shared across every
                # node) points at this, not at this node's own IP, so
                # losing this one node doesn't take the Kubernetes API
                # endpoint down with it. All control-plane nodes must sit
                # on the same L2 segment for VIP failover (gratuitous ARP)
                # to work.
                vip = {
                  ip = local.control_plane_vip
                }
                routes = [
                  {
                    network = "0.0.0.0/0"
                    gateway = local.lan_gateway
                  }
                ]
              }
            ]
          }
          # Lets an in-cluster CronJob (apps/homelab/platform/talos-backup)
          # call the Talos API to take etcd snapshots, scoped to the
          # narrowest role that exists for this - os:etcd:backup grants
          # nothing beyond "take a snapshot and read it back", not general
          # node/API access.
          features = {
            kubernetesTalosAPIAccess = {
              enabled                     = true
              allowedRoles                = ["os:etcd:backup"]
              allowedKubernetesNamespaces = ["talos-backup"]
            }
          }
          # Disk encryption deliberately NOT configured (see FTL-201):
          # nodeID only protects against this disk being physically removed
          # and read elsewhere, not against the realistic threat on this
          # stand (the whole mini PC taken) - and systemDiskEncryption can't
          # be added later without a full wipe, so the decision is made
          # once, here, rather than left half-configured.
          #
          # etcd is sensitive to clock skew between members (Raft lease/
          # election timeouts) - Talos blocks kubelet/etcd startup until
          # time is synced, but a fresh mini PC's CMOS battery can start
          # with a large enough offset that this matters on first boot.
          # Explicit, reliable server pool instead of Talos's own default.
          time = {
            servers = ["time.cloudflare.com", "pool.ntp.org"]
          }
        }
        cluster = {
          etcd = {
            advertisedSubnets = [local.lan_subnet]
            # Separate unauthenticated, metrics-only listener - the normal
            # client port (2379) requires mTLS, which would mean wiring
            # etcd's client cert/key/ca into vmagent's scrape config for a
            # single read-only endpoint. Paired with
            # apps/homelab/platform/victoria-metrics kubeEtcd.endpoints in
            # argo-apps.
            extraArgs = {
              "listen-metrics-urls" = "http://0.0.0.0:2381"
            }
          }
          # The one load-bearing difference from Hetzner's own patch: no
          # hcloud-cloud-controller-manager exists here to initialize the
          # node, so kubelet must NOT run with --cloud-provider=external,
          # or it waits forever for a CCM that will never show up.
          externalCloudProvider = {
            enabled = false
          }
        }
      }),
      # Cilium runs in ipam.mode: kubernetes here (not its own
      # cluster-pool IPAM) - per-node podCIDR size is this flag, not a
      # Cilium setting. Kubernetes' own default is a /24 (254 usable)
      # per node regardless of the overall pod_subnets size, and this
      # can't change after bootstrap without a full CIDR migration.
      # /21 (2046 usable) matches kubelet's maxPods bump below - picked
      # for headroom, not because this hardware (16 cores/64GB) can
      # realistically run anywhere near that many real pods; the actual
      # ceiling will be CPU/RAM/disk long before pod-IP exhaustion.
      # pod_subnets (cluster.hcl) is a /16 - 3 nodes x /21 uses a small
      # fraction of it either way, so there's no cost to this being
      # generous.
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "KubeControllerManagerConfig"
        extraArgs = {
          "node-cidr-mask-size-ipv4" = "21"
        }
      }),
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "KubeProxyConfig"
        enabled    = false
      }),
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "UnattendedInstallConfig"
        installer = {
          # The talos provider auto-fills this field with its OWN default
          # installer image/tag (observed: a schematic unrelated to ours)
          # regardless of the talos_version input - that input only
          # affects which config schema/fields are valid to render, not
          # this field. schematic_id is PER-NODE (cluster.hcl's
          # nodes[name].talos_schematic_id), not shared across the
          # cluster - reusing one schematic across different CPU
          # vendors/GPUs is a real, silent bug (confirmed community
          # precedent: a mismatched node gets no microcode updates for its
          # actual CPU, and a present GPU's driver never loads, with no
          # error anywhere) - see cluster.hcl's comment on that field before
          # assuming node-1/node-2 can keep node-3's value once their real
          # hardware is known.
          image = "factory.talos.dev/metal-installer/${n.talos_schematic_id}:${local.talos_version}"
        }
        provisioning = {
          diskSelector = {
            # install_disk comes from this node's own cluster.hcl entry -
            # VERIFY the real device path via dmesg on this box's first
            # boot before ever applying. Don't copy another node's value
            # blind - confirmed on node-1 that a box with multiple visible
            # M.2 slots can still only populate one NVMe device.
            match = "disk.dev_path == \"${n.install_disk}\""
          }
          # wipe: true - disk alone only picks the install TARGET, it does
          # NOT imply wiping (that's this separate, default-false flag).
          # Needed because a fresh/reused NVMe's prior contents are
          # unknown - without it, install can fail partway through
          # partition writes.
          wipe = true
        }
      }),
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "ResolverConfig"
        nameservers = [
          { address = "1.1.1.1" },
          { address = "8.8.8.8" }
        ]
      }),
      # Delete the provider-generated KubeNodeConfig (which has the default
      # node-role.kubernetes.io/control-plane: NoSchedule taint) so it can
      # be replaced below (no taint = scheduling allowed - all 3
      # control-plane nodes are the only compute this cluster has, there
      # are no separate workers).
      <<-EOT
        apiVersion: v1alpha1
        kind: KubeNodeConfig
        $patch: delete
      EOT
      ,
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "KubeNodeConfig"
        nodeIP = {
          validSubnets = [local.lan_subnet]
        }
        labels = {
          "node-role.kubernetes.io/control-plane" = ""
        }
      }),
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "KubeletConfig"
        config = {
          # Same OOM-protection mechanism as Hetzner's
          # (.common/talos/machine_configuration.hcl). Default maxPods
          # (110) is Kubernetes' own tested/supported ceiling, not a hard
          # limit. 500 matches the /21 node-cidr-mask-size-ipv4 above
          # (2046 usable IPs per node) - picked for headroom against future
          # pod growth, not because this hardware can realistically run
          # that many real pods; CPU/RAM is the actual ceiling, not this
          # number or the podCIDR size. Both this and the mask size are
          # bootstrap-time decisions - can't change the mask without a
          # full CIDR migration, so sized generously once, here.
          maxPods = 500
          systemReserved = {
            cpu    = "250m"
            memory = "${n.kubelet_system_reserved_gi}Gi"
          }
          kubeReserved = {
            cpu    = "250m"
            memory = "${n.kubelet_kube_reserved_gi}Gi"
          }
          evictionHard = {
            "memory.available"  = "${n.kubelet_system_reserved_gi}Gi"
            "nodefs.available"  = "10%"
            "nodefs.inodesFree" = "5%"
            "imagefs.available" = "15%"
          }
          podPidsLimit = 4096
          evictionSoft = {
            "memory.available" = "1.5Gi"
          }
          evictionSoftGracePeriod = {
            "memory.available" = "1m30s"
          }
        }
      }),
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "KubeAPIServerConfig"
        resources = {
          requests = {
            cpu    = "1"
            memory = "${n.apiserver_request_memory_gi}Gi"
          }
          limits = {
            memory = "${n.apiserver_limit_memory_gi}Gi"
          }
        }
        # DefaultTolerationSeconds admission plugin flags - these belong to
        # kube-apiserver, not kube-controller-manager (an earlier edit put
        # them on KubeControllerManagerConfig, which crash-loops on
        # "unknown flag"). Upstream default is 5m for both - on a 3-node
        # cluster, losing one node leaves pods scheduled there unevicted
        # (and their Services still routing to them) for the full 5 minutes
        # before eviction. Lowered per FTL-261's prerequisites to 30s/45s,
        # trading a slightly higher chance of evicting pods during a
        # transient network blip for much faster failover.
        extraArgs = {
          "default-not-ready-toleration-seconds"   = "30"
          "default-unreachable-toleration-seconds" = "45"
        }
      }),
      # Talos disables anonymous kube-apiserver auth by default (CIS
      # hardening, since v1.1.0-beta.2) via the StructuredAuthenticationConfig
      # it always passes as --authentication-config - the legacy
      # --anonymous-auth flag has no effect once that's set. Without this,
      # argo-apps' own oidc-discovery-public-viewer ClusterRoleBinding
      # (granting system:unauthenticated read on these same two paths) is
      # dead code: an anonymous request is rejected at authentication,
      # before RBAC is ever consulted. Needed for toolhive's vmcp to verify
      # Kubernetes-issued subject tokens during RFC 8693 token exchange
      # (vmcp-token-refresher CronJob) - it fetches this cluster's own JWKS
      # unauthenticated, as a normal OIDC relying party would.
      #
      # The Talos v1alpha1 wrapper has exactly one field, `configuration:` -
      # everything inside it is the verbatim upstream Kubernetes
      # apiserver.config.k8s.io AuthenticationConfiguration object, not
      # Talos-defined fields. `jwt: []` must stay present (no omitempty on
      # that field upstream) even though no JWT authenticators are added
      # here.
      #
      # Critically, this whole `configuration:` block REPLACES Talos's own
      # default authentication-config wholesale (merge:"replace") rather
      # than merging into it - and that default is what grants anonymous
      # access to /livez, /readyz and /healthz, which kube-apiserver's own
      # liveness/readiness/startup probes hit. Omitting those three paths
      # here would 401 the apiserver's own health probes and crash-loop it
      # - they are carried forward below for that reason, not because
      # toolhive needs them. Scoped otherwise to the minimum: these 5
      # paths only, nothing else; no JWT authenticators configured.
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "KubeAuthenticationConfig"
        configuration = {
          apiVersion = "apiserver.config.k8s.io/v1beta1"
          kind       = "AuthenticationConfiguration"
          jwt        = []
          anonymous = {
            enabled = true
            conditions = [
              { path = "/livez" },
              { path = "/readyz" },
              { path = "/healthz" },
              { path = "/openid/v1/jwks" },
              { path = "/.well-known/openid-configuration" }
            ]
          }
        }
      }),
      yamlencode({
        apiVersion     = "v1alpha1"
        kind           = "KubeNetworkConfig"
        podSubnets     = local.pod_subnets
        serviceSubnets = local.service_subnets
      }),
      # Same as Hetzner: Talos's bundled Flannel is disabled, Cilium is
      # installed separately via Helm instead, for parity across clusters.
      <<-EOT
        apiVersion: v1alpha1
        kind: KubeFlannelCNIConfig
        $patch: delete
      EOT
      ,
      # Separate v1alpha1 document, not a field under machine.network -
      # that's the whole point: this is what replaces the old
      # machine.network.hostname mechanism in Talos 1.12+.
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "HostnameConfig"
        hostname   = name
        auto       = "off"
      }),
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "VolumeConfig"
        name       = "EPHEMERAL"
        provisioning = {
          maxSize = n.ephemeral_size
          grow    = false
        }
      }),
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "UserVolumeConfig"
        name       = "workload"
        volumeType = "partition"
        provisioning = {
          diskSelector = {
            match = "system_disk"
          }
          minSize = "100GiB"
          grow    = true
        }
        filesystem = {
          type = "xfs"
        }
      })
    ]
  }
}

dependency "secrets" {
  config_path = "${get_repo_root()}/clusters/the-lamp/talos/secrets"
  # "plan" deliberately excluded: talos_machine_configuration parses these as
  # real PEM material even during plan, so a mock value would crash instead
  # of a clean "apply talos/secrets first" error.
  mock_outputs_allowed_terraform_commands = ["validate", "output", "init", "destroy"]
  mock_outputs = {
    machine_secrets = {
      certs = {
        etcd               = { cert = "fake", key = "fake" }
        k8s                = { cert = "fake", key = "fake" }
        k8s_aggregator     = { cert = "fake", key = "fake" }
        k8s_serviceaccount = { key = "fake" }
        os                 = { cert = "fake", key = "fake" }
      }
      cluster = {
        id     = "fake"
        secret = "fake"
      }
      secrets = {
        aescbc_encryption_secret    = "fake"
        bootstrap_token             = "fake"
        secretbox_encryption_secret = "fake"
      }
      trustdinfo = {
        token = "fake"
      }
    }
  }
}

inputs = {
  # VIP, not any one node's own IP - see control_plane_vip in cluster.hcl.
  cluster_endpoint = "https://${local.control_plane_vip}:6443"
  machine_secrets  = dependency.secrets.outputs.machine_secrets

  nodes = {
    for name, n in local.nodes : name => {
      machine_type   = n.role
      config_patches = local.node_patches[name]
    }
  }
}
