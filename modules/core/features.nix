_:
let
  workstation = [ "workstation" ];
  everywhere = [
    "workstation"
    "mobile"
  ];

  flags = {
    desktop = {
      description = "Interactive workstation UI (GUI apps, compositor support, theming). Does NOT control baseline CLI tools, the shell, tmux or the editor: they run on hosts with no display.";
      profiles = workstation;
    };
    development = {
      description = "Editor language servers and formatters, direnv with its dev-shell integration, and the repo-agnostic dev CLI tools. Python is the only global runtime; every other toolchain comes from each repo's flake dev shell.";
      profiles = workstation;
    };
    ops = {
      description = "Infrastructure tooling: hcloud with its Hetzner token, the GoDaddy credentials, the sops-held ssh aliases for the work servers (`ssh prod`, `ssh next`, ...), and the NixOS installer ISO builder.";
      profiles = workstation;
    };
    docker = {
      description = "Docker: virtualisation.docker, the client tools and a weekly image prune.";
      profiles = workstation;
    };
    incus = {
      description = "Incus with KVM: a NAT bridge and a dir storage pool from a preseed, plus `vm <image> [incus launch flags]` for a throwaway VM from the images: remote that is deleted when its shell exits. Turns on the nftables firewall backend.";
      profiles = workstation;
    };
    peers = {
      description = "srv LAN peer discovery: announce the host as `<flakeAttr>.home.arpa` and reach the other lanHosts by name over ssh. The srv daemon runs it where features.srv is on; elsewhere (the phone) a login shell starts `srv peer run`.";
      profiles = everywhere;
    };
    openssh = {
      description = "Inbound ssh: authorize the machine's own ssh key, and on the phone run an unprivileged sshd on its lanHosts port. services.openssh itself stays unconditional on NixOS so the installer ISO keeps its remote-debug path.";
      profiles = everywhere;
    };
    lys = {
      description = "The lys desktop: the lys-wm compositor and its session, the lys-shell bar, the lys-login display manager and lock, the settings app, files, viewer, polkit agent, Secret Service, power policy and boot splash.";
      profiles = workstation;
    };
    theming = {
      description = "Theme packages and settings (GTK, Qt, icons, cursor, fonts, the boot splash).";
      profiles = workstation;
    };
    media = {
      description = "Image, video and audio tooling.";
      profiles = workstation;
    };
    vpn = {
      description = "The GlobalProtect VPN: a NetworkManager openconnect profile provisioned from sops, signed into and toggled from lys-shell's network widget, plus a suspend/resume restore hook.";
      profiles = workstation;
    };
    srv = {
      description = "The srv local-site server; 'srv install' owns CA trust and DNS.";
      profiles = workstation;
    };
    treeman = {
      description = "treeman per-worktree DB orchestrator plus the treemand user daemon.";
      profiles = workstation;
    };
    claudeCode = {
      description = "Claude Code CLI and its managed settings. Global MCP servers come from programs.mcp.servers (each aspect registers its own); per-repo .mcp.json adds more.";
      profiles = everywhere;
    };
    antigravity = {
      description = "Antigravity CLI (`agy`), sharing the MCP servers, rules, skills and hooks of Claude Code.";
      profiles = workstation;
    };
    browsers = {
      description = "Web browsers (Firefox, Google Chrome, Ladybird) and their managed policies, plus the Obscura headless browser and its MCP server.";
      profiles = workstation;
    };
    slack = {
      description = "Slack desktop client.";
      profiles = workstation;
    };
    radicle = {
      description = "The rad CLI and a Radicle node as a user service, under the identity held in sops, so Radicle repositories (PengVIn updates among them) sync.";
      profiles = workstation;
    };
    figma = {
      description = "Figma Desktop from the stubbedev/figma-linux flake, with its desktop entry and the figma:// handler.";
      profiles = workstation;
    };
  };
in
{
  flake.modules.homeManager.features =
    { config, lib, ... }:
    {
      options.features = lib.mapAttrs (
        _: flag:
        lib.mkOption {
          type = lib.types.bool;
          default = builtins.elem config.host.profile flag.profiles;
          defaultText = lib.literalMD "on for the ${lib.concatStringsSep " and " flag.profiles} profile";
          inherit (flag) description;
        }
      ) flags;
    };

  # The fallback matters: the installer ISO imports every NixOS aspect but
  # declares no home-manager user, so there is nothing to read.
  flake.modules.nixos.features =
    { config, lib, ... }:
    {
      options.stubbe.userFeatures = lib.mkOption {
        type = lib.types.attrsOf lib.types.bool;
        internal = true;
        description = "The primary user's `features.*` flags, for NixOS aspects to gate on.";
      };

      config.stubbe.userFeatures =
        let
          inherit (config.host) primaryUser;
        in
        if config.home-manager.users ? ${primaryUser} then
          config.home-manager.users.${primaryUser}.features
        else
          lib.mapAttrs (_: _: false) flags;
    };
}
