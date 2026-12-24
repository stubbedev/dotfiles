{ inputs, ... }:
{
  # Creates the machine's own post-quantum age identity at the given path when
  # there is none, and publishes its recipient next to it as <path>.pub.
  # sops-nix's generateKey writes the key in place, so an interrupted first run
  # leaves a truncated identity that fails every later decryption.
  stubbe.pkgsLib.ageIdentity =
    { final, stubbe, ... }:
    stubbe.bashApp {
      name = "age-identity";
      runtimeInputs = [
        final.age
        final.coreutils
      ];
      text = ''
        identity_file=$1
        recipient_file=$identity_file.pub
        dir=$(dirname "$identity_file")

        tmp=""
        trap 'rm -f "$tmp"' EXIT

        install_file() {
          local mode=$1 target=$2 content=$3
          tmp=$(mktemp "$target.XXXXXX")
          printf '%s\n' "$content" >"$tmp"
          chmod "$mode" "$tmp"
          sync "$tmp"
          mv "$tmp" "$target"
          sync "$dir"
        }

        if [ ! -e "$identity_file" ]; then
          install -d -m 0755 "$dir"
          identity=$(age-keygen -pq)
          install_file 0600 "$identity_file" "$identity"
        fi
        chmod 0600 "$identity_file"

        if ! recipient=$(age-keygen -y "$identity_file"); then
          echo "age-identity: $identity_file holds no usable age identity; restore it, or move it away to have a new one generated" >&2
          exit 1
        fi
        if [ ! -e "$recipient_file" ] || [ "$(<"$recipient_file")" != "$recipient" ]; then
          install_file 0644 "$recipient_file" "$recipient"
        fi
      '';
    };

  flake.modules.homeManager.secrets =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [ inputs.sops-nix.homeManagerModules.sops ];

      sops.age = {
        keyFile = "${config.xdg.dataHome}/sops-nix/key.txt";
        sshKeyPaths = [ "${config.home.homeDirectory}/.ssh/id_ed25519" ];
      };

      systemd.user.services.sops-nix.Service.ExecStartPre = lib.escapeShellArgs [
        (lib.getExe pkgs.stubbe.ageIdentity)
        config.sops.age.keyFile
      ];

      home.sessionVariables = {
        SOPS_AGE_KEY_FILE = config.sops.age.keyFile;
        SOPS_AGE_KEY_CMD = lib.escapeShellArgs [
          (lib.getExe pkgs.ssh-to-age)
          "-private-key"
          "-i"
          (lib.head config.sops.age.sshKeyPaths)
        ];
      };

      home.packages = with pkgs; [
        sops
        ssh-to-age
        age
      ];
    };

  flake.modules.nixos.secrets =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [ inputs.sops-nix.nixosModules.sops ];

      system.activationScripts = lib.mkIf (config.sops.age.keyFile != null) {
        ageIdentity = lib.escapeShellArgs [
          (lib.getExe pkgs.stubbe.ageIdentity)
          config.sops.age.keyFile
        ];
        setupSecrets.deps = [ "ageIdentity" ];
      };
    };
}
