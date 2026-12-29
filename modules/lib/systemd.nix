{ lib }:

let
  unitAttrMap = {
    description = "Description";
    documentation = "Documentation";
    requires = "Requires";
    wants = "Wants";
    upholds = "Upholds";
    after = "After";
    before = "Before";
    bindsTo = "BindsTo";
    partOf = "PartOf";
    conflicts = "Conflicts";
    requisite = "Requisite";
    onFailure = "OnFailure";
    onSuccess = "OnSuccess";
  };

  toList = v: if v == null then [ ] else lib.toList v;

  normalizeTarget = t: if t == "multi-user.target" then "default.target" else t;
  normalizeTargets = v: if lib.isList v then map normalizeTarget v else normalizeTarget v;

  appendAttr =
    name: extra: base:
    if extra == [ ] then
      base
    else
      base
      // {
        ${name} = toList (base.${name} or null) ++ extra;
      };

  commonSections = unit: {
    Unit =
      lib.concatMapAttrs (
        k: iniKey:
        let
          v = unit.${k} or null;
        in
        lib.optionalAttrs (v != null && v != [ ] && v != "") {
          ${iniKey} = normalizeTargets v;
        }
      ) unitAttrMap
      // (unit.unitConfig or { });
    Install = lib.filterAttrs (_: v: v != [ ]) {
      WantedBy = map normalizeTarget (toList (unit.wantedBy or null));
      RequiredBy = map normalizeTarget (toList (unit.requiredBy or null));
    };
  };

  # Convert an attrset of environment variables to unquoted `KEY=VALUE` strings,
  # omitting nulls and preserving Nix store references for path values.
  envToList =
    env:
    lib.mapAttrsToList (k: v: "${k}=${if lib.isPath v then "${v}" else toString v}") (
      lib.filterAttrs (_: v: v != null) env
    );

  # Translate a NixOS-style systemd service attrset into Home Manager's INI shape.
  toHmIni =
    unit:
    commonSections unit
    // {
      Service = appendAttr "Environment" (envToList (unit.environment or { })) (
        unit.serviceConfig or { }
      );
    };

  # Translate a NixOS-style systemd socket attrset into Home Manager's INI shape.
  toHmIniSocket =
    sock:
    commonSections sock
    // {
      Socket = lib.pipe (sock.socketConfig or { }) [
        (appendAttr "ListenStream" (toList (sock.listenStreams or null)))
        (appendAttr "ListenDatagram" (toList (sock.listenDatagrams or null)))
      ];
    };
in
{
  inherit
    envToList
    toHmIni
    toHmIniSocket
    ;
}
