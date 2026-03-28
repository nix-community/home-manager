{ config, pkgs, ... }:
{
  programs.aerc = {
    enable = true;
    package = config.lib.test.mkStubPackage {
      name = "aerc";
      buildScript = ''
        mkdir -p $out/share/aerc
        cat > $out/share/aerc/binds.conf <<'BINDS'
        <C-c> = :prompt 'Quit?' quit<Enter>

        [messages]
        q = :prompt 'Quit?' quit<Enter>

        [terminal]
        $noinherit = true
        BINDS
      '';
    };
    includeDefaultBinds = true;
    extraConfig.general.unsafe-accounts-conf = true;
    extraBinds = {
      global."<C-t>" = ":term<Enter>";
      messages.q = ":quit<Enter>";
    };
  };

  accounts.email.accounts.example = {
    address = "example@mail.invalid";
    realName = "Example";
    primary = true;
    aerc = {
      enable = true;
      extraBinds.messages.d = ":move Trash<Enter>";
    };
  };

  nmt.script =
    let
      dir =
        if (pkgs.stdenv.hostPlatform.isDarwin && !config.xdg.enable) then
          "home-files/Library/Preferences/aerc"
        else
          "home-files/.config/aerc";
    in
    ''
      assertFileContent ${dir}/binds.conf ${./include-default-binds.expected}
    '';
}
