# Branch of the pkgs.stubbe helper tree (see ./default.nix).
# Config-file generators: one per pkgs.formats format.
_: {
  stubbe.pkgsLib.gen =
    { final, ... }:
    let
      viaFormat = fmt: name: fmt.generate name;
    in
    {
      json = viaFormat (final.formats.json { });
      toml = viaFormat (final.formats.toml { });
      yaml = viaFormat (final.formats.yaml { });
    };
}
