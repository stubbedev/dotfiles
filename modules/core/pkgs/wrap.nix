_: {
  stubbe.pkgsLib = {
    wrapPackage =
      { final, lib, ... }:
      {
        pkg,
        flags ? [ ],
        env ? { },
        unset ? [ ],
        run ? [ ],
        includeUpstream ? true,
      }:
      let
        exe = baseNameOf (lib.getExe pkg);

        wrapperArgs = lib.escapeShellArgs (
          lib.concatLists [
            (lib.concatMap (f: [
              "--add-flags"
              f
            ]) flags)
            (lib.concatLists (
              lib.mapAttrsToList (k: v: [
                "--set"
                k
                v
              ]) env
            ))
            (lib.concatMap (k: [
              "--unset"
              k
            ]) unset)
            (lib.concatMap (c: [
              "--run"
              c
            ]) run)
          ]
        );
      in
      final.symlinkJoin {
        name = "${lib.getName pkg}-${pkg.version or "wrapped"}";
        paths = [
          (final.runCommand "${lib.getName pkg}-wrappers" { nativeBuildInputs = [ final.makeWrapper ]; } ''
            makeWrapper ${lib.getExe' pkg exe} $out/bin/${exe} ${wrapperArgs}
          '')
        ]
        ++ lib.optional includeUpstream pkg;
        meta = (pkg.meta or { }) // {
          mainProgram = exe;
          outputsToInstall = [ "out" ];
        };
      };

  };
}
