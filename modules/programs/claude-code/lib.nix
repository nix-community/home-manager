{ lib, pkgs }:
let
  jsonFormat = pkgs.formats.json { };
in
{
  mkHelpers =
    { configDir }:
    let
      mkSourceEntry =
        content: if lib.hm.strings.isPathLike content then { source = content; } else { text = content; };

      mkMarketplaceEntry = _name: content: {
        source = {
          source = "directory";
          path = content;
        };
      };
    in
    {
      inherit mkMarketplaceEntry;

      mkHookEntries =
        attrs:
        lib.mapAttrs' (
          name: content:
          lib.nameValuePair "${configDir}/hooks/${name}" ((mkSourceEntry content) // { executable = true; })
        ) attrs;

      mkInstalledMarketplaceEntry =
        name: content:
        (mkMarketplaceEntry name content)
        // {
          installLocation = content;
          lastUpdated = "1970-01-01T00:00:00Z";
          autoUpdate = false;
        };

      mkMarkdownEntries =
        subdir: attrs:
        lib.mapAttrs' (
          name: content: lib.nameValuePair "${configDir}/${subdir}/${name}.md" (mkSourceEntry content)
        ) attrs;

      # Legacy list entries have no user-supplied name, so derive one from the
      # source's base name. Store paths yield unstable names like
      # `bxa1s0m3h4sh-source`, which is why the attribute set form is preferred.
      derivePluginName =
        plugin:
        builtins.unsafeDiscardStringContext (
          lib.strings.sanitizeDerivationName (baseNameOf (toString plugin))
        );

      # A plugin that ships its own manifest is linked as a whole, since Claude
      # Code refuses component paths that resolve outside the plugin directory.
      # Plugins without a manifest are copied into `$out` so a manifest can be
      # synthesized alongside them and all component paths stay inside the
      # plugin directory. `pkgs.symlinkJoin` cannot be used here: it symlinks
      # leaf files into another store path, which Claude Code refuses and its
      # `agents/` and `commands/` scanners drop.
      mkPluginEntry = name: plugin: {
        inherit name;
        source = pkgs.runCommand "claude-code-${name}" { } ''
          source=${lib.escapeShellArg "${plugin}"}
          if [[ -e "$source/.claude-plugin/plugin.json" ]]; then
            ln -s "$source" "$out"
          else
            mkdir -p "$out"
            cp -R "$source/." "$out/"
            chmod -R u+w "$out"
            install -Dm644 ${
              jsonFormat.generate "claude-code-${name}.json" {
                inherit name;
              }
            } "$out/.claude-plugin/plugin.json"
          fi
        '';
      };

      mkRecursiveDirAttrs =
        subdir: dir:
        lib.optionalAttrs (dir != null) {
          "${configDir}/${subdir}" = {
            source = dir;
            recursive = true;
          };
        };

      mkSkillEntry =
        name: content:
        if lib.isPath content && lib.pathIsDirectory content then
          lib.nameValuePair "${configDir}/skills/${name}" {
            source = content;
            recursive = true;
          }
        else if lib.isPath content then
          lib.nameValuePair "${configDir}/skills/${name}/SKILL.md" { source = content; }
        else if lib.hm.strings.isPathLike content then
          lib.nameValuePair "${configDir}/skills/${name}" {
            source = pkgs.runCommandLocal "claude-code-skill-${lib.strings.sanitizeDerivationName name}" { } ''
              source=${lib.escapeShellArg "${content}"}
              if [[ -d "$source" ]]; then
                ln -s "$source" "$out"
              elif [[ -f "$source" ]]; then
                mkdir -p "$out"
                ln -s "$source" "$out/SKILL.md"
              else
                echo "Claude Code skill source '$source' is neither a file nor a directory" >&2
                exit 1
              fi
            '';
            recursive = true;
          }
        else
          lib.nameValuePair "${configDir}/skills/${name}/SKILL.md" {
            text = content;
          };
    };
}
