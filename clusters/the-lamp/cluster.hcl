locals {
  environment  = "the-lamp"
  cluster_name = "the-lamp"

  talos_version      = "v1.14.7"
  kubernetes_version = "1.37.3"

  talos_extensions   = ["siderolabs/amd-ucode", "siderolabs/amdgpu", "siderolabs/realtek-firmware", "siderolabs/iscsi-tools", "siderolabs/util-linux-tools"]
  talos_architecture = "x86"

  pod_subnets     = ["172.26.0.0/16"]
  service_subnets = ["172.27.0.0/16"]

  lan_subnet  = "192.168.8.0/24"
  lan_gateway = "192.168.8.1"

  control_plane_vip = "192.168.8.10"

  nodes = {
    "the-lamp-node-1" = {
      ip                          = "192.168.8.11"
      interface                   = "enp2s0"
      install_disk                = "/dev/nvme0n1"
      ephemeral_size              = "150GiB"
      talos_schematic_id          = "04ca2b904efab5acd5978378b143d810475cd37241e0d5485b6f13c19ddc6b65"
      role                        = "controlplane"
      ram_gb                      = 64
      kubelet_system_reserved_gi  = 1
      kubelet_kube_reserved_gi    = 1
      apiserver_request_memory_gi = 4
      apiserver_limit_memory_gi   = 8
    }
    "the-lamp-node-2" = {
      ip                          = "192.168.8.12"
      interface                   = "enp2s0"
      install_disk                = "/dev/nvme0n1"
      ephemeral_size              = "150GiB"
      talos_schematic_id          = "04ca2b904efab5acd5978378b143d810475cd37241e0d5485b6f13c19ddc6b65"
      role                        = "controlplane"
      ram_gb                      = 64
      kubelet_system_reserved_gi  = 1
      kubelet_kube_reserved_gi    = 1
      apiserver_request_memory_gi = 4
      apiserver_limit_memory_gi   = 8
    }
    "the-lamp-node-3" = {
      ip                          = "192.168.8.13"
      interface                   = "enp2s0"
      install_disk                = "/dev/nvme0n1"
      ephemeral_size              = "150GiB"
      talos_schematic_id          = "04ca2b904efab5acd5978378b143d810475cd37241e0d5485b6f13c19ddc6b65"
      role                        = "controlplane"
      ram_gb                      = 64
      kubelet_system_reserved_gi  = 1
      kubelet_kube_reserved_gi    = 1
      apiserver_request_memory_gi = 4
      apiserver_limit_memory_gi   = 8
    }
  }

  bootstrap_node = "the-lamp-node-1"
}
