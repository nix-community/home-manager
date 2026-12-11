{ config, realPkgs, ... }:

{
  xdg.configHome = "${config.home.homeDirectory}/custom-config";

  programs.browserpass = {
    enable = true;
    browsers = [
      "brave"
      "chrome"
      "chromium"
      "firefox"
      "librewolf"
      "vivaldi"
    ];
  };

  nixpkgs.overlays = [ (_self: _super: { inherit (realPkgs) browserpass; }) ];

  nmt.script = ''
    for dir in "BraveSoftware/Brave-Browser" "google-chrome" "chromium" "vivaldi"; do
      assertFileExists "home-files/custom-config/$dir/NativeMessagingHosts/com.github.browserpass.native.json"
      assertPathNotExists "home-files/.config/$dir/NativeMessagingHosts/com.github.browserpass.native.json"
    done

    for dir in "google-chrome" "chromium" "vivaldi"; do
      assertFileExists "home-files/custom-config/$dir/policies/managed/com.github.browserpass.native.json"
      assertPathNotExists "home-files/.config/$dir/policies/managed/com.github.browserpass.native.json"
    done

    for dir in ".mozilla" ".librewolf"; do
      assertFileExists "home-files/$dir/native-messaging-hosts/com.github.browserpass.native.json"
    done
  '';
}
