{
  profileType ? "legacy",
  enableCompletion ? true,
  nullPackage ? false,
}:
{
  config,
  lib,
  realPkgs,
  ...
}:

let
  completionHome = realPkgs.runCommand "zsh-completion-profiles" { } ''
    for profile in \
      "$out/home/.nix-profile" \
      "$out/home/.local/state/nix/profile" \
      "$out/home with 'quotes'/.nix-profile" \
      "$out/home[abc]/.nix-profile" \
      "$out/external"; do
      mkdir -p "$profile/share/zsh/site-functions" \
        "$profile/share/zsh/${realPkgs.zsh.version}/functions" \
        "$profile/share/zsh/vendor-completions"
      cp ${../../../../home-manager/completion.zsh} \
        "$profile/share/zsh/site-functions/_home-manager"
      printf '%s\n' '#compdef hm-version' 'return 0' \
        > "$profile/share/zsh/${realPkgs.zsh.version}/functions/_hm_version"
      printf '%s\n' '#compdef hm-vendor' 'return 0' \
        > "$profile/share/zsh/vendor-completions/_hm_vendor"
      printf '%s\n' '#compdef hm-precedence' \
        'typeset -g HM_COMPLETION_ORIGIN=home-manager' \
        > "$profile/share/zsh/site-functions/_hm_precedence"
    done

    mkdir -p "$out/inherited/share/zsh/site-functions"
    printf '%s\n' '#compdef hm-precedence' \
      'typeset -g HM_COMPLETION_ORIGIN=inherited' \
      > "$out/inherited/share/zsh/site-functions/_hm_precedence"
  '';

  homeName =
    if profileType == "quoted" then
      "home with 'quotes'"
    else if profileType == "glob" then
      "home[abc]"
    else
      "home";
  profileDirectory =
    if profileType == "external" then "${completionHome}/external" else config.home.profileDirectory;

  checkCompletions = realPkgs.writeText "check-zsh-completions.zsh" ''
    setopt ERR_EXIT
    # Do not pick up completions from the host running the test
    fpath=(${realPkgs.zsh}/share/zsh/$ZSH_VERSION/functions)

    if [[ ''${TEST_PRESEED_CACHE-} == 1 ]]; then
      autoload -U compinit
      compinit -d "$HOME/.zcompdump"
    fi

    source "$TEST_ZSHRC"

    if [[ $TEST_COMPLETION_ENABLED == false ]]; then
      if (( ''${+_comps} )); then
        print -u2 'Completion was initialized despite enableCompletion = false'
        exit 1
      fi
      exit 0
    fi

    for entry in home-manager:_home-manager hm-version:_hm_version hm-vendor:_hm_vendor; do
      completionCommand=''${entry%%:*}
      completionFunction=''${entry#*:}
      if [[ ''${_comps[$completionCommand]-} != $completionFunction ]]; then
        print -u2 "Completion for $completionCommand was not registered ($TEST_SCENARIO)"
        exit 1
      fi
      autoload +X "$completionFunction"
    done

    # A profile already in NIX_PROFILES must not add duplicate fpath entries
    for relative in share/zsh/site-functions share/zsh/$ZSH_VERSION/functions share/zsh/vendor-completions; do
      expected="$TEST_PROFILE/$relative"
      matches=0
      for actual in "''${fpath[@]}"; do
        if [[ $actual == "$expected" ]]; then
          (( matches += 1 ))
        fi
      done
      if (( matches != 1 )); then
        print -u2 "Expected exactly one fpath entry for $expected"
        exit 1
      fi
    done

    # Preserve completion precedence for profiles supplied by the environment
    autoload -Uz _hm_precedence
    _hm_precedence
    [[ $HM_COMPLETION_ORIGIN == $TEST_EXPECTED_ORIGIN ]]
  '';
in
{
  # Home file targets cannot carry a derivation context
  # Keep the fixture as an explicit test dependency below instead
  home.homeDirectory = lib.mkForce (
    builtins.unsafeDiscardStringContext "${completionHome}/${homeName}"
  );
  # This tests generated zsh configuration, independently of the package
  # activation script's handling of quoted home directories
  home.activation.installPackages = lib.mkIf (profileType == "quoted") (
    lib.mkForce (lib.hm.dag.entryAnywhere "")
  );

  nix.assumeXdg = profileType == "xdg";
  submoduleSupport = lib.mkIf (profileType == "external") {
    enable = true;
    externalPackageInstall = true;
  };

  programs.zsh = {
    inherit enableCompletion;
    enable = true;
    package = if nullPackage then null else realPkgs.zsh;
    dotDir = config.home.homeDirectory;
    history.path = "/dev/null";
    # compaudit's cache file count treats brackets in fpath as patterns.
    # Isolate shell expansion here; the other fixtures cover cache refresh
    completionInit =
      if profileType == "glob" then
        "autoload -U compinit && compinit -D"
      else
        ''autoload -U compinit && compinit -d "$HOME/.zcompdump"'';
    initContent = lib.mkIf (profileType == "glob") (lib.mkBefore "setopt GLOB_SUBST");
  };

  nmt.script = ''
    set -e
    test -d ${completionHome}
    testHome=$(mktemp -d)
    configFile="$TESTED/home-files/.zshrc"
    ${lib.optionalString (profileType == "external") ''
      # The build sandbox cannot create /etc/profiles/per-user. Relocate only
      # that profile; keep the generated completion initialization intact
      substitute "$configFile" "$testHome/zshrc" \
        --replace-quiet ${lib.escapeShellArg config.home.profileDirectory} \
          ${lib.escapeShellArg profileDirectory}
      configFile="$testHome/zshrc"
    ''}

    checkCompletions() {
      local scenario=$1 expectedOrigin=$2
      shift 2
      env -i HOME="$testHome" PATH="$PATH" \
        __ETC_ZSHENV_SOURCED=1 __NIXOS_SET_ENVIRONMENT_DONE=1 \
        TEST_ZSHRC="$configFile" TEST_SCENARIO="$scenario" \
        TEST_PROFILE=${lib.escapeShellArg profileDirectory} \
        TEST_COMPLETION_ENABLED=${lib.boolToString enableCompletion} \
        TEST_EXPECTED_ORIGIN="$expectedOrigin" \
        "$@" ${realPkgs.zsh}/bin/zsh -df ${checkCompletions}
    }

    checkCompletions unset home-manager
    checkCompletions empty home-manager NIX_PROFILES=
    checkCompletions incomplete inherited NIX_PROFILES=${completionHome}/inherited
    ${lib.optionalString
      (
        !lib.elem profileType [
          "quoted"
          "glob"
        ]
      )
      ''
        checkCompletions duplicates inherited \
          NIX_PROFILES="${completionHome}/inherited ${profileDirectory} ${profileDirectory}"
      ''
    }
    ${lib.optionalString (enableCompletion && profileType != "glob") ''
      checkCompletions cached home-manager TEST_PRESEED_CACHE=1
    ''}
  '';
}
