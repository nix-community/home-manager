{ lib, realPkgs, ... }:
{
  # The engine's own tests. Where the sandbox allows local sockets (Linux),
  # they also run every scenario against a throwaway lakeFS quickstart.
  nmt.script = ''
    export HOME=$(mktemp -d)
    ${lib.optionalString realPkgs.stdenv.hostPlatform.isLinux ''
      export LAKEFS=${lib.getExe realPkgs.lakefs}
      export LAKECTL=${lib.getExe realPkgs.lakectl}
      export RCLONE=${lib.getExe realPkgs.rclone}
    ''}
    ${realPkgs.python3.interpreter} -B -m unittest discover \
      --start-directory ${../../../../modules/services/lakefs-sync} \
      --pattern 'test_*.py'
  '';
}
