{ pkgs, ... }:

{
  xdg.mimeApps = {
    enable = true;
    associations = {
      added = {
        "image/png" = [
          "foo1.desktop"
          "foo2.desktop"
          "foo1.desktop"
          "foo3.desktop"
        ];
        "image/jpeg" = "foo4.desktop";
      };
      removed = {
        "image/png" = [
          "foo5.desktop"
          "foo5.desktop"
        ];
      };
    };
    defaultApplications = {
      "image/png" = [
        "default1.desktop"
        "test.desktop"
        "default2.desktop"
        "default1.desktop"
      ];
    };
    defaultApplicationPackages = [
      (pkgs.makeDesktopItem {
        type = "Application";
        name = "test";
        desktopName = "Test";
        mimeTypes = [
          "image/png"
          "image/svg+xml"
        ];
      })
      (pkgs.runCommand "nested-desktop-entry" { } ''
        mkdir -p "$out/share/applications" "$out/share/desktop-entries/nested"
        ln -s ../desktop-entries "$out/share/applications/.vendor"
        cat > "$out/share/desktop-entries/nested/viewer.desktop" <<'EOF'
        [Desktop Entry]
        Type=Application
        Name=Viewer
        Exec=true
        mimetype=image/gif;
        MimeType=application/pdf;image/PNG;image/png;
        EOF
      '')
    ];
  };

  nmt.script = ''
    assertFileExists home-files/.config/mimeapps.list
    assertFileContent \
      home-files/.config/mimeapps.list \
      ${./mime-apps-basics-expected.ini}
  '';
}
