locals {
  environment  = "homelab"
  cluster_name = "homelab"
  # Upgraded in-place from the original v1.9.0/1.31.4 bootstrap through
  # v1.10-v1.14 via homelab/talos/{kubernetes_upgrade,os_upgrade}. v1.14.2
  # itself had been stuck (talosctl reported success but the node never
  # rebooted into it, 3x) - it turned out to just need a real power cycle,
  # which happened as a side effect of the physical network move; confirmed
  # live via `talosctl version` (Server Tag: v1.14.2) post-move.
  # Bumped to v1.14.6 (latest stable as of 2026-11-16, confirmed via
  # GitHub releases) in the same os_upgrade run that adds the amdgpu
  # extension below - already needs a reboot either way, so combining
  # the patch bump with the extension change costs no extra downtime.
  talos_version      = "v1.14.6"
  kubernetes_version = "1.36.5"

  # System extensions baked into the installer image (Image Factory slugs).
  # amd-ucode for the UM890 Pro's Ryzen CPU. amdgpu adds the amdgpu kernel
  # driver + linux-firmware for the Radeon 780M iGPU (Vulkan/RADV
  # inference workloads need /dev/dri/renderD*, which only appears once
  # this driver is loaded) - add a NIC driver extension here too if the
  # box's chipset turns out to need one (check once the hardware is in
  # hand).
  talos_extensions   = ["siderolabs/amd-ucode", "siderolabs/amdgpu"]
  talos_architecture = "x86"

  # Pod/service subnets advertised into the same tailnet Hetzner's own
  # subnet router uses (172.20.0.0/16 pods / 172.21.0.0/16 services) - these
  # must NOT overlap. 172.24/172.25 is the next free-looking block but is
  # NOT verified against oracle-prod-0/1 or anything else already
  # advertised - check the Tailscale admin console (Machines -> routes)
  # before first apply.
  pod_subnets     = ["172.24.0.0/16"]
  service_subnets = ["172.25.0.0/16"]

  # Moving off the shared home LAN (192.168.1.0/24) onto the dedicated
  # GL.iNet WISP-mode router's own default LAN range, now that it's in
  # hand. cluster.etcd.advertisedSubnets and kubelet.nodeIP.validSubnets
  # both key off lan_subnet already (not a literal IP), so they pick up the
  # new range automatically - no separate edit needed there.
  lan_subnet  = "192.168.8.0/24"
  lan_gateway = "192.168.8.1"

  # Floats (Talos VIP, gratuitous ARP) to whichever control-plane node is
  # currently healthy - cluster_endpoint (homelab/talos/machine_config)
  # points here, not at any one node's own IP, so losing one control-plane
  # node doesn't take the Kubernetes API endpoint down with it. All 3
  # control-plane nodes must be on the same L2 segment (this LAN) for VIP
  # failover (gratuitous ARP) to actually work. Pick a free address on
  # lan_subnet, outside the router's DHCP range, before the first apply -
  # not yet verified against the real DHCP pool.
  # talosctl's own endpoints (homelab/talos/access's `nodes`) stay the
  # physical node IPs below, never this VIP - see FTL-201 (using a VIP as
  # the talosctl management endpoint is a documented Talos anti-pattern:
  # if etcd/apiserver goes down, the VIP disappears with it, taking away
  # exactly the access needed to diagnose that).
  control_plane_vip = "192.168.8.10"

  # One entry per physical node, keyed by hostname (stable across a reinstall
  # that keeps the same box, unlike IP). This map is the single source of
  # truth for homelab/talos/{machine_config,apply_config,access} - add a
  # node by adding one entry here, nothing else needs touching (see
  # homelab/README.md's "Adding a node" section).
  #
  # Keys are assigned by BOOTSTRAP ORDER for the FULL REBUILD (FTL-201), not
  # by which physical box existed first: the new cluster is bootstrapped
  # fresh on one of the new 1TB boxes (homelab-node-1), joined by the second
  # new 1TB box (homelab-node-2), and only once both are verified healthy
  # with data restored from backup does the CURRENT live machine (2TB after
  # its disk upgrade) get wiped and joined last, as homelab-node-3 - never
  # homelab-node-1, even though it's the box that physically existed first.
  # Don't let "node-1" drift back to meaning "the original box" here.
  #
  # install_disk: verify the REAL device path via dmesg on this box's FIRST
  # boot before ever applying - do not copy another node's value blind.
  # The current/future-node-3 box confirmed via boot dmesg: a single "nvme
  # nvme0" device, i.e. /dev/nvme0n1, despite having multiple M.2 slots
  # physically present - the two new boxes have NOT been confirmed yet.
  #
  # kubelet_system_reserved_gi / kubelet_kube_reserved_gi / apiserver_*:
  # sized from a real OOM incident on this stand (kube-apiserver was picked
  # as OOM-kill victim once pod limits summed past allocatable) - all 3
  # nodes share the same 64GB RAM profile (confirmed with the operator), so
  # the same numbers are repeated per entry rather than derived from ram_gb
  # by a guessed formula. Re-derive by hand if a future node has
  # meaningfully different RAM.
  #
  # talos_schematic_id: per-node, NOT shared - confirmed via community
  # precedent (github.com/nickdavies/homelab PR#435) that reusing one
  # schematic across different CPU vendors/GPUs is a real, silent bug, not
  # theoretical: a node gets no microcode updates for its ACTUAL cpu, and a
  # present-but-unmatched GPU's driver never loads, with no error anywhere.
  # homelab-node-3's ID below is confirmed correct for its real hardware
  # (Ryzen + Radeon 780M, amd-ucode+amdgpu). homelab-node-1/-2 reuse it only
  # as a placeholder - if those boxes turn out to be different hardware,
  # re-derive their own schematic via a live factory.talos.dev POST for
  # whatever extensions actually match them, same process already used for
  # node-3 when amdgpu was added (see machine_config's install.image
  # comment) - do NOT assume this ID is correct for different hardware.
  nodes = {
    "homelab-node-1" = {
      # PLACEHOLDER - fill in once this (new, not-yet-racked) box's real
      # LAN IP/interface/disk are known. This is the bootstrap node for the
      # rebuilt cluster - etcd is bootstrapped here first, before
      # homelab-node-2 joins and long before homelab-node-3 (the current
      # live box) is wiped and added.
      ip                          = "192.168.8.12"                                                     # TODO: confirm - not yet assigned on the real LAN
      interface                   = "enp2s0"                                                           # TODO: verify via `talosctl get links` on this box's actual first boot
      install_disk                = "/dev/nvme0n1"                                                     # TODO: VERIFY via dmesg on this box's actual first boot - do not assume
      talos_schematic_id          = "9c1d1b442d73f96dcd04e81463eb20000ab014062d22e1b083e1773336bc1dd5" # TODO: re-derive if this box's CPU/GPU differs from node-3 - see note above
      role                        = "controlplane"
      ram_gb                      = 64
      kubelet_system_reserved_gi  = 1
      kubelet_kube_reserved_gi    = 1
      apiserver_request_memory_gi = 4
      apiserver_limit_memory_gi   = 8
    }
    "homelab-node-2" = {
      # PLACEHOLDER - second new 1TB box, joins right after node-1 (don't
      # linger with only 2 control-plane members - see FTL-201).
      ip                          = "192.168.8.13"                                                     # TODO: confirm - not yet assigned on the real LAN
      interface                   = "enp2s0"                                                           # TODO: verify via `talosctl get links` on this box's actual first boot
      install_disk                = "/dev/nvme0n1"                                                     # TODO: VERIFY via dmesg on this box's actual first boot - do not assume
      talos_schematic_id          = "9c1d1b442d73f96dcd04e81463eb20000ab014062d22e1b083e1773336bc1dd5" # TODO: re-derive if this box's CPU/GPU differs from node-3 - see note above
      role                        = "controlplane"
      ram_gb                      = 64
      kubelet_system_reserved_gi  = 1
      kubelet_kube_reserved_gi    = 1
      apiserver_request_memory_gi = 4
      apiserver_limit_memory_gi   = 8
    }
    "homelab-node-3" = {
      # The CURRENT live box (UM890 Pro) - real, already-confirmed values.
      # Joins LAST, after it's been wiped and its disk upgraded to 2TB
      # (FTL-230) - stays serving the CURRENT single-node cluster under the
      # separate, still-applied old config until that cutover happens; this
      # entry describes its role in the NEW cluster being prepared here,
      # not its current live state.
      ip = "192.168.8.11"
      # Confirmed via console output at first boot: this box has two
      # Realtek 2.5GbE NICs (enp2s0, enp3s0), not one - using enp2s0 as
      # primary. Switch to enp3s0 here (and re-render config.yaml) if the
      # other physical port ends up being the one actually cabled.
      interface    = "enp2s0"
      install_disk = "/dev/nvme0n1"
      # amd-ucode + amdgpu (Ryzen CPU, Radeon 780M iGPU for Vulkan/RADV
      # inference) - re-derived via a live factory.talos.dev POST
      # (2026-11-16) when amdgpu was added to talos_extensions above. Must
      # stay in sync with os_upgrade/node-1's talos_schematic_id for this
      # same physical box.
      talos_schematic_id          = "9c1d1b442d73f96dcd04e81463eb20000ab014062d22e1b083e1773336bc1dd5"
      role                        = "controlplane"
      ram_gb                      = 64 # disk upgraded to 2TB as part of the rebuild (FTL-201/FTL-230) - this node ends up hosting Immich's library.
      kubelet_system_reserved_gi  = 1
      kubelet_kube_reserved_gi    = 1
      apiserver_request_memory_gi = 4
      apiserver_limit_memory_gi   = 8
    }
  }

  # Key into `nodes` above - the node etcd is bootstrapped on and the
  # kubeconfig is fetched from for the REBUILT cluster. This is
  # homelab-node-1 (a new box) by design - see the bootstrap-order note on
  # `nodes` above. Adding node-2/node-3 after the initial bootstrap never
  # moves this.
  bootstrap_node = "homelab-node-1"
}
