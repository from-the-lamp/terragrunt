# homelab

Bare-metal Talos cluster (UM890 Pro mini PCs, 64GB RAM each), reachable only over Tailscale,
behind a dedicated WISP-mode router (not the shared home LAN) - no public Load Balancer, no
cloud provider. Every node is control-plane (see FTL-201) - a Talos VIP
(`env.hcl`'s `control_plane_vip`) fronts the Kubernetes API instead of any one node's own
address. See `apps/homelab/platform` in `infra/argo-apps` for the GitOps side (forked from
`apps/hetzner-infra/platform`).

Unlike `hetzner/`/`prod-0/`/`prod-1/`, there's no `hetzner/`-style resource layer here (network,
firewall, load balancer, node servers) - the node is physical hardware you flash and plug in, not
something `terraform apply` creates. What IS here, in `homelab/talos/`, mirrors Hetzner's own
`hetzner/talos/*` units almost exactly (same modules, same `talos` provider) - only the inputs
differ, since there's no load balancer/hcloud-node dependency to wire up and the network is
static instead of DHCP+metadata-service-provided.

## Before you start

Check `env.hcl`'s `nodes` map: each entry's `interface` is a placeholder until that box's first
boot (real name only known from `talosctl get links` once it's up), and `install_disk` must be
verified via dmesg on that specific box too - never copied blind from another node. Also verify
in the Tailscale admin console (Machines -> routes) that `pod_subnets`/`service_subnets` don't
collide with oracle-prod-0/1 or anything else already advertised in the tailnet - flagged inline
in `env.hcl` too.

## Why Terraform, if there's no cloud resource to create

Not for creating the node - for everything that happens *after* it exists:

- `homelab/talos/secrets` - generates this cluster's root PKI (`talos_machine_secrets`). Doesn't
  need the node to exist at all; can be applied the moment this directory exists.
- `homelab/talos/machine_config` - renders the full machine configuration YAML for EVERY node in
  `env.hcl`'s `nodes` map in one go (`data.talos_machine_configuration`, a pure data source, no
  live node needed either - one `for_each` instance per map entry, keyed by node name). The
  output is a map of rendered configs; `homelab:config NODE=<name>` pulls one out for
  `homelab:config-server` to serve - see the bootstrap steps below.
- `homelab/talos/access` - runs `talos_machine_bootstrap` (the one-time etcd init, same thing
  `talosctl bootstrap` does, targeted at `env.hcl`'s `bootstrap_node` key) and
  `talos_cluster_kubeconfig` (fetches kubeconfig to `./kubeconfig.yaml`). Needs the bootstrap
  node already up and configured - satisfied by fetching its config from the router at boot, not
  by Terraform itself.
- `homelab/talos/apply_config` - re-applies config to every already-bootstrapped node in the
  `nodes` map (version bumps, patch changes) via `talosctl apply-config`, reviewable through the
  same git-plan/apply flow as every other change in this repo instead of a one-off manual
  command.

`os_upgrade`/`kubernetes_upgrade` units (Hetzner has both) aren't set up yet - add them the same
way `hetzner/talos/os_upgrade`/`kubernetes_upgrade` are structured once there's an actual Talos
or Kubernetes version bump to do. Not needed to get the node running.

## Bootstrap

1. **Generate the cluster secrets and render the machine config - no hardware needed yet:**

   ```bash
   cd homelab/talos/secrets && terragrunt apply
   cd ../machine_config && terragrunt apply
   ```

   This renders a machine config for every node currently in `env.hcl`'s `nodes` map, not just
   one - add an entry there first for whichever node you're bringing up.

2. **Serve the rendered config over HTTP from your own machine**, via a small nginx container
   (`homelab/talos/config-server/Dockerfile`) - no router config, no USB partitioning, just a
   plain HTTP GET at boot:

   ```bash
   task homelab:config-server   # builds + runs nginx, verifies it answers locally, prints your LAN IP
   ```

   Use the printed LAN IP (not `127.0.0.1` - the node fetches this over the network) as the host
   in the next step. Stop the container once the node has bootstrapped
   (`docker rm -f homelab-config-server`) - it serves real cluster secrets, don't leave it running
   indefinitely. If the node can't reach it: check macOS Firewall (System Settings -> Network ->
   Firewall) and whether your router has client/AP isolation enabled (blocks WiFi devices from
   reaching each other, which breaks this if the node is on a different link than your machine).

3. **Build the boot ISO** with `talos.config` pointed at that server, and flash it:

   ```bash
   task homelab:boot-iso-http CONFIG_URL=http://<your-lan-ip>:8000/config.yaml
   lsblk                                 # or diskutil list on macOS - find the device path
   task homelab:flash DEVICE=/dev/sdX IMG=homelab/_generated/boot-http.iso
   ```

   `homelab:flash` prints the target device and the current block device list, then asks you to
   retype the device path before running `dd` - there's no way to invoke it with a device path
   that silently goes unconfirmed. Confirm the box's actual NIC chipset once you have it in hand;
   some Realtek 2.5GbE parts need their own extension added to `.tasks/homelab.yml`'s schematic
   customization to be recognized at all - see also the known RTL8125 PXE/iPXE incompatibility if
   you ever want network boot instead of USB (not fixed upstream, don't rely on it for this box).

4. **Boot the node.** Plug in the USB stick, power on. It installs, fetches the config over HTTP
   from your machine, applies it, and comes up already configured with its static IP - no console
   interaction needed beyond watching for the real NIC interface name (and the real NVMe device
   path, via dmesg - don't assume it matches another node's) on first boot. Update that node's
   entry in `env.hcl`'s `nodes` map from what you actually see, re-render (`homelab:config
   NODE=<name>`), and re-flash if either guess was wrong.

5. **Bootstrap etcd and fetch kubeconfig:**

   ```bash
   cd homelab/talos/access && terragrunt apply
   # -> ./kubeconfig.yaml
   ```

6. **Install the CNI and External Secrets via Terraform** (nothing schedules without a CNI -
   `cluster.network.cni.name: none` in the machine config deliberately disables Talos's bundled
   Flannel; ESO has to exist before most apps' ExternalSecrets can resolve):

   ```bash
   cd homelab/helm/kube-system/cilium && terragrunt apply
   cd ../../external-secrets/external-secrets && terragrunt apply
   cd ../external-secrets-stores && terragrunt apply
   ```

   These three mirror `hetzner/helm/kube-system/cilium` and `hetzner/helm/external-secrets/*`
   exactly (same shared module, same chart names/versions) - only the provider wiring differs
   (talks to the node's own IP instead of a load balancer).

7. **No ArgoCD gets installed on this cluster.** There is exactly one ArgoCD in this whole org
   (Hetzner's), and it already manages oracle-prod-0/prod-1 as *external* clusters via registered
   kubeconfigs rather than running its own ArgoCD per cluster - homelab follows the same pattern,
   registered in `hetzner/helm/argocd/argocd/terragrunt.hcl`'s `externalClusters` list as
   `"homelab"`. (An earlier draft of this runbook had homelab running its own ArgoCD via
   Terraform - that was wrong: the shared `projects` chart in `infra/argo-apps` declares every
   environment's AppProject/ApplicationSet in one `values.yaml`, applied by that single ArgoCD -
   a second ArgoCD applying the same chart would also try to manage Hetzner's and prod-0/1's
   AppProjects with `destination: in-cluster` resolving to *this* cluster instead.)

   Once this node is up, push its kubeconfig into Hetzner's Vault so that `externalClusters`
   entry actually resolves:

   ```bash
   cd homelab/talos/access
   terragrunt output -raw kubeconfig_raw | base64 -w0 > /tmp/kubeconfig-homelab.b64
   vault kv patch toolhive kubeconfig-homelab=@/tmp/kubeconfig-homelab.b64
   rm /tmp/kubeconfig-homelab.b64
   ```

   From that point, Hetzner's ArgoCD syncs `apps/homelab/platform/*` into this cluster the same
   way it already does for prod-0/1 - including `vault`, `external-secrets`'s ClusterSecretStore
   consumer apps, and `local-path-provisioner` (which needs nothing beforehand - no
   ExternalSecret dependency, so it syncs whenever ArgoCD gets to it).

8. **Vault bootstrap-order caveat.** Most apps under `apps/homelab/platform` set
   `externalSecrets: name: vault`, resolved against the ClusterSecretStore step 6 already
   created - but that store only works once `apps/homelab/platform/vault` (an ordinary
   ArgoCD-managed app, not Terraform) is actually up and unsealed. Until then those apps' synced
   ExternalSecrets just sit unresolved and ArgoCD retries - same self-healing behavior Hetzner
   relies on, not something unique to homelab.

## Adding a node

Add one entry to `env.hcl`'s `nodes` map (hostname key, `ip`/`interface`/`install_disk`/`role`/
`ram_gb`/kubelet+apiserver memory fields - copy the shape of an existing entry, never its
`install_disk`/`interface` values blind, those are per-box). Nothing else in
`homelab/talos/{machine_config,apply_config,access}` needs editing - `machine_config` and
`apply_config` are single terragrunt units that render/apply every node in the map via
`for_each`, and `access`'s `nodes`/`bootstrap_node` are derived from the same map. `bootstrap_node`
in `env.hcl` stays pointed at whichever node etcd was first bootstrapped on - adding a node never
moves it; etcd only needs bootstrapping once.

Per-node manual steps still apply, same as the original bootstrap, just repeated for the new
node: render its config (`homelab:config NODE=<name>`), serve it, build and flash its own USB
stick (the config URL/path is node-specific once there's more than one node, so point
`boot-iso-http`'s `CONFIG_URL` at that node's own rendered file), and boot it. Once it's up and
reachable, `cd homelab/talos/apply_config && terragrunt apply` re-applies every node's current
config (idempotent for the ones already up to date) so the new node picks up anything it missed
by fetching an older config at boot.
