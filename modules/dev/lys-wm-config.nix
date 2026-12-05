{ referenceHome, ... }:
{
  perSystem =
    { pkgs, ... }:
    let
      configYaml = referenceHome.xdg.configFile."lys-wm/config.yaml".source;
    in
    {
      checks.lys-wm-config = pkgs.stubbe.check {
        name = "lys-wm-config";
        timeout = 60;
        nativeBuildInputs = [ pkgs.lys-wm ];
        text = ''
          set -euo pipefail

          export HOME="$(mktemp -d)"
          lys-wm --check-config --config ${configYaml}
          touch "$out"
        '';
      };
    };
}
