{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.ssh-agent;

  # x11-ssh-askpass needs an X server, which macOS doesn't ship.
  darwinAskpass = pkgs.writeScript "ssh-askpass-osascript" ''
    #!/usr/bin/osascript
    on run argv
      set promptType to system attribute "SSH_ASKPASS_PROMPT"
      if promptType is "confirm" then
        display dialog (item 1 of argv) buttons {"Deny", "Allow"} cancel button "Deny" with title "ssh-agent"
        return "yes"
      else if promptType is "none" then
        display dialog (item 1 of argv) buttons {"Dismiss"} with title "ssh-agent"
        return ""
      end if
      return text returned of (display dialog (item 1 of argv) default answer "" with hidden answer with title "ssh-agent")
    end run
  '';

  # Pull graphical env from the user manager at prompt time (matches NixOS's
  # programs.ssh.askPasswordWrapper).
  askpassProgram =
    if pkgs.stdenv.hostPlatform.isDarwin then
      cfg.askpassword.program
    else
      pkgs.writeShellScript "ssh-askpass-wrapper" ''
        set -eu
        eval export $(${lib.getExe' pkgs.systemd "systemctl"} --user show-environment \
          | ${lib.getExe pkgs.gnugrep} -E '^(DISPLAY|WAYLAND_DISPLAY|XAUTHORITY)=')
        exec ${cfg.askpassword.program} "$@"
      '';
in
{
  meta.maintainers = [
    lib.maintainers.bmrips
    lib.hm.maintainers.lheckemann
    lib.hm.maintainers.master-hax
  ];

  imports =
    map (shell: lib.mkRemovedOptionModule [ "services" "ssh-agent" "enable${shell}Integration" ] "")
      [
        "Bash"
        "Zsh"
        "Fish"
        "Nushell"
      ];

  options.services.ssh-agent = {
    enable = lib.mkEnableOption "OpenSSH private key agent";

    package = lib.mkPackageOption pkgs "openssh" { };

    socket = lib.mkOption {
      type = lib.types.str;
      default = "ssh-agent";
      example = "ssh-agent/socket";
      description = ''
        The agent's socket; interpreted as a suffix to {env}`$XDG_RUNTIME_DIR`
        on Linux and `$(getconf DARWIN_USER_TEMP_DIR)` on macOS.
      '';
    };

    defaultMaximumIdentityLifetime = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = null;
      example = 3600;
      description = ''
        Set a default value for the maximum lifetime in seconds of identities added to the agent.
      '';
    };

    pkcs11Whitelist = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = lib.literalExpression ''[ "''${pkgs.tpm2-pkcs11}/lib/*" ]'';
      description = ''
        Specify a list of approved path patterns for PKCS#11 and FIDO authenticator middleware libraries. When using the -s or -S options with {manpage}`ssh-add(1)`, only libraries matching these patterns will be accepted.

        See {manpage}`ssh-agent(1)`.
      '';
    };

    askpassword = {
      enable = lib.mkEnableOption "askpass integration for the ssh-agent";

      program = lib.mkOption {
        type = lib.types.path;
        default =
          if pkgs.stdenv.hostPlatform.isDarwin then
            "${darwinAskpass}"
          else
            "${pkgs.x11_ssh_askpass}/libexec/x11-ssh-askpass";
        defaultText = lib.literalMD ''
          `"''${pkgs.x11_ssh_askpass}/libexec/x11-ssh-askpass"` on Linux,
          a script showing native dialogs with {command}`osascript` on macOS
        '';
        example = lib.literalExpression "lib.getExe pkgs.lxqt.lxqt-openssh-askpass";
        description = ''
          Askpass executable for the agent to invoke when a passphrase or PIN is needed.
          See {manpage}`ssh-add(1)` for `SSH_ASKPASS`.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {

    # ssh client doesn't inherit ssh-agent.service env; export here so first-use prompts (FIDO2 PIN etc.) use askpass too
    home.sessionVariables = lib.mkIf cfg.askpassword.enable {
      SSH_ASKPASS = askpassProgram;
      # "prefer" needs DISPLAY or WAYLAND_DISPLAY, which macOS doesn't set
      SSH_ASKPASS_REQUIRE =
        if pkgs.stdenv.hostPlatform.isDarwin then
          ''$(if [ -n "$SSH_CONNECTION" ]; then echo prefer; else echo force; fi)''
        else
          "prefer";
    };

    sshAuthSock = {
      enable = true;
      initialization =
        let
          socketPath =
            if pkgs.stdenv.hostPlatform.isDarwin then
              "$(${lib.getExe pkgs.getconf} DARWIN_USER_TEMP_DIR)/${cfg.socket}"
            else
              "$XDG_RUNTIME_DIR/${cfg.socket}";
        in
        {
          bash = ''export SSH_AUTH_SOCK="${socketPath}"'';
          fish = ''set -x SSH_AUTH_SOCK "${socketPath}"'';
          nushell = "$env.SSH_AUTH_SOCK = ${
            if pkgs.stdenv.hostPlatform.isDarwin then
              ''$"(${lib.getExe pkgs.getconf} DARWIN_USER_TEMP_DIR)/${cfg.socket}"''
            else
              ''$"($env.XDG_RUNTIME_DIR)/${cfg.socket}"''
          }";
        };
      systemd.socketProviderUnit = "ssh-agent.service";
    };

    systemd.user.services.ssh-agent = {
      Install.WantedBy = [ "default.target" ];
      Unit = {
        Description = "SSH authentication agent";
        Documentation = "man:ssh-agent(1)";
      };
      Service = {
        ExecStart = "${lib.getExe' cfg.package "ssh-agent"} -D -a %t/${cfg.socket}${
          lib.optionalString (
            cfg.defaultMaximumIdentityLifetime != null
          ) " -t ${toString cfg.defaultMaximumIdentityLifetime}"
        }${
          lib.optionalString (
            cfg.pkcs11Whitelist != [ ]
          ) " -P '${lib.concatStringsSep "," cfg.pkcs11Whitelist}'"
        }";
        SuccessExitStatus = 2;
        Environment = lib.mkIf cfg.askpassword.enable [
          "SSH_ASKPASS=${askpassProgram}"
          "SSH_ASKPASS_REQUIRE=force"
        ];
      };
    };

    launchd.agents.ssh-agent = {
      enable = true;
      config = {
        ProgramArguments = [
          (lib.getExe pkgs.bash)
          "-c"
          ''${lib.getExe' cfg.package "ssh-agent"} -D -a "$(${lib.getExe pkgs.getconf} DARWIN_USER_TEMP_DIR)/${cfg.socket}"${
            lib.optionalString (
              cfg.defaultMaximumIdentityLifetime != null
            ) " -t ${toString cfg.defaultMaximumIdentityLifetime}"
          }${
            lib.optionalString (
              cfg.pkcs11Whitelist != [ ]
            ) " -P '${lib.concatStringsSep "," cfg.pkcs11Whitelist}'"
          }''
        ];
        EnvironmentVariables = lib.mkIf cfg.askpassword.enable {
          SSH_ASKPASS = toString askpassProgram;
          SSH_ASKPASS_REQUIRE = "force";
        };
        KeepAlive = {
          Crashed = true;
          SuccessfulExit = false;
        };
        ProcessType = "Background";
        RunAtLoad = true;
      };
    };
  };
}
