{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkOption types;

  cfg = config.xdg.mimeApps;

  strListOrSingleton = with types; coercedTo (either (listOf str) str) lib.toList (listOf str);

in
{
  meta.maintainers = with lib.maintainers; [ euxane ];

  options.xdg.mimeApps = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether to manage {file}`$XDG_CONFIG_HOME/mimeapps.list`.

        The generated file is read-only. Each section keeps only the first
        occurrence of each desktop ID for a given MIME type.
      '';
    };

    # descriptions from
    # https://specifications.freedesktop.org/mime-apps-spec/mime-apps-spec-1.0.1.html

    associations.added = mkOption {
      type = types.attrsOf strListOrSingleton;
      default = { };
      example = {
        "mimetype1" = [
          "foo1.desktop"
          "foo2.desktop"
          "foo3.desktop"
        ];
        "mimetype2" = "foo4.desktop";
        "image/*" = "foo5.desktop";
      };
      description = ''
        Defines additional associations of applications with
        mimetypes, as if the .desktop file was listing this mimetype
        in the first place.

        Keys ending in `*` are treated as prefix globs. They are expanded
        against all MIME types known to the shared-mime-info database before
        being written to `mimeapps.list`. Exact keys take precedence over glob
        matches, e.g., `"text/html"` overrides `"text/*"`.
      '';
    };

    associations.removed = mkOption {
      type = types.attrsOf strListOrSingleton;
      default = { };
      example = {
        "mimetype1" = "foo5.desktop";
        "text/*" = "foo6.desktop";
      };
      description = ''
        Removes associations of applications with mimetypes, as if the
        .desktop file was *not* listing this
        mimetype in the first place.

        Keys ending in `*` are treated as prefix globs. They are expanded
        against all MIME types known to the shared-mime-info database before
        being written to `mimeapps.list`.
      '';
    };

    defaultApplications = mkOption {
      type = types.attrsOf strListOrSingleton;
      default = { };
      example = {
        "mimetype1" = [
          "default1.desktop"
          "default2.desktop"
        ];
        "text/*" = "default3.desktop";
        "text/html" = "default4.desktop";
      };
      description = ''
        The default application to be used for a given mimetype. This
        is, for instance, the one that will be started when
        double-clicking on a file in a file manager. If the
        application is no longer installed, the next application in
        the list is attempted, and so on.

        Keys ending in `*` are treated as prefix globs. They are
        expanded against all MIME types known to the shared-mime-info
        database before being written to `mimeapps.list`. Exact keys
        take precedence over glob matches, e.g., `"text/html"`
        overrides `"text/*"`.
      '';
    };

    defaultApplicationPackages = mkOption {
      type = types.listOf types.package;
      default = [ ];
      example = [
        pkgs.eog
        pkgs.evince
      ];
      description = ''
        Packages whose `.desktop` files will be used to establish default
        mimetype associations.

        For each MIME type, desktop IDs from these packages are appended to
        [](#opt-xdg.mimeApps.defaultApplications) in package order. Desktop
        IDs already listed for that MIME type are skipped.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      assertions = [
        (lib.hm.assertions.assertPlatform "xdg.mimeApps" pkgs lib.platforms.linux)
      ];

      # Deprecated but still used by some applications.
      xdg.dataFile."applications/mimeapps.list".source = config.xdg.configFile."mimeapps.list".source;

      xdg.configFile."mimeapps.list".source =
        let
          joinValues = lib.mapAttrs (_: ids: lib.concatStringsSep ";" (lib.unique ids));

          associations = {
            "Added Associations" = joinValues cfg.associations.added;
            "Removed Associations" = joinValues cfg.associations.removed;
            "Default Applications" = joinValues cfg.defaultApplications;
          };

          generateSection =
            title: attrs:
            let
              globs = lib.filterAttrs (key: _: lib.hasSuffix "*" key) attrs;
              exact = lib.filterAttrs (key: _: !(lib.hasSuffix "*" key)) attrs;

              generateItems = lib.mapAttrsToList (
                key: value:
                "generateMimeItem ${
                  lib.escapeShellArgs [
                    key
                    value
                  ]
                }"
              );
            in
            /* bash */ ''
              declare -A entries=()
              ${lib.concatStringsSep "\n" (generateItems globs ++ generateItems exact)}
              if [[ -s "$out" ]]; then printf '\n' >> "$out"; fi
              printf '%s\n' ${lib.escapeShellArg "[${title}]"} >> "$out"

              for mime in "''${!entries[@]}"; do
                printf '%s=%s\n' "$mime" "''${entries[$mime]}"
              done | sort >> "$out"
            '';

          baseFile = pkgs.runCommand "mimeapps.list" { } ''
            generateMimeItem() {
              local mime="$1" app="$2" type prefix

              if [[ $mime == *\* ]]; then
                prefix="''${mime%\*}"

                while IFS= read -r type; do
                  if [[ -n $type && $type == "$prefix"* ]]; then
                    entries["$type"]="$app"
                  fi
                done < ${pkgs.shared-mime-info}/share/mime/types
              else
                entries["$mime"]="$app"
              fi
            }

            ${lib.concatStringsSep "\n" (lib.mapAttrsToList generateSection associations)}
          '';

          # With default application packages merged into the generated base file.
          mergedFile = pkgs.runCommand "mimeapps.list" { ps = cfg.defaultApplicationPackages; } ''
            export PATH=$PATH:${pkgs.crudini}/bin
            export LC_ALL=C # to make ''${mime,,} behave as expected

            # Merge in memory and call crudini once: one call per MIME type
            # takes minutes for packages that register hundreds of types.
            declare -A defaults=()
            while IFS= read -r line; do
              line="''${line#*\] }"
              if [[ $line == *' = '* ]]; then
                mime="''${line%% = *}"
                defaults["''${mime,,}"]="''${line#* = }"
              fi
            done < <(crudini --get --format=lines ${baseFile} 'Default Applications' 2>/dev/null || true)

            for p in $ps; do
              apps="$p/share/applications"
              [[ -d $apps ]] || continue
              while IFS= read -r -d "" path; do
                # The desktop file ID replaces "/" in the relative path with "-".
                name="''${path#"$apps"/}"
                name="''${name//\//-}"
                mimes=$(awk '
                  /^\[/ { inEntry = ($0 == "[Desktop Entry]") }
                  inEntry && /^MimeType[ \t]*=/ { sub(/^[^=]*=[ \t]*/, ""); print; exit }
                ' "$path" 2>/dev/null || true)
                IFS=';' read -ra list <<< "$mimes"
                for mime in "''${list[@]}"; do
                  if [[ -n $mime ]]; then
                    mime="''${mime,,}"
                    # Keep the first occurrence of each desktop ID in priority order.
                    [[ ";''${defaults[$mime]-};" == *";$name;"* ]] && continue
                    defaults["$mime"]="''${defaults[$mime]:+''${defaults[$mime]};}$name"
                  fi
                done
              done < <(find -L "$apps" -type f -name '*.desktop' -print0 | sort -z)
            done

            install -m644 ${baseFile} $out
            if (( ''${#defaults[@]} )); then
              {
                echo '[Default Applications]'
                for mime in "''${!defaults[@]}"; do
                  printf '%s=%s\n' "$mime" "''${defaults[$mime]}"
                done | sort
              } | crudini --merge --ini-options=nospace $out
            fi
          '';
        in
        if cfg.defaultApplicationPackages == [ ] then baseFile else mergedFile;
    })
  ];
}
