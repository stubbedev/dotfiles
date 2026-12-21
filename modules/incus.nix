let
  bridge = "incusbr0";
  incusPackage = pkgs: pkgs.incus-lts;
in
{
  flake.modules.nixos.incus =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    lib.mkIf config.stubbe.userFeatures.incus {
      virtualisation.incus = {
        enable = true;
        package = incusPackage pkgs;
        preseed = {
          config."images.remote_cache_expiry" = "3";
          networks = [
            {
              name = bridge;
              type = "bridge";
              config = {
                "ipv4.address" = "10.231.0.1/24";
                "ipv4.nat" = "true";
                "ipv6.address" = "none";
              };
            }
          ];
          storage_pools = [
            {
              name = "default";
              driver = "dir";
            }
          ];
          profiles = [
            {
              name = "default";
              config."security.secureboot" = "false";
              devices = {
                eth0 = {
                  name = "eth0";
                  network = bridge;
                  type = "nic";
                };
                root = {
                  path = "/";
                  pool = "default";
                  type = "disk";
                };
              };
            }
          ];
        };
      };

      virtualisation.docker.daemon.settings.ip-forward-no-drop = true;

      networking = {
        nftables.enable = true;
        firewall.trustedInterfaces = [ bridge ];
        networkmanager.unmanaged = [
          "interface-name:${bridge}"
          "interface-name:tap*"
        ];
      };

      users.users.${config.host.primaryUser}.extraGroups = [ "incus-admin" ];
    };

  flake.modules.homeManager.incus =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      vm = pkgs.stubbe.bashApp {
        name = "vm";
        runtimeInputs = [
          (incusPackage pkgs).client
          pkgs.coreutils
        ];
        text = ''
          if (( $# == 0 )); then
            exec incus image list images: type=virtual-machine "architecture=$(uname -m)" --columns ld --format compact
          fi

          image=$1
          shift
          name=vm-$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')

          incus launch "images:$image" "$name" --vm --ephemeral "$@"
          trap 'if incus info "$name" >/dev/null 2>&1; then incus stop --force "$name"; fi' EXIT

          deadline=$((SECONDS + 120))
          until incus exec "$name" -- true 2>/dev/null; do
            if (( SECONDS >= deadline )); then
              echo "vm: the agent in $name did not come up within 120s" >&2
              exit 1
            fi
            sleep 1
          done

          incus shell "$name"
        '';
      };
    in
    {
      home.packages = lib.mkIf config.features.incus [ vm ];
    };
}
