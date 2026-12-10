{
  config,
  lib,
  ...
}: let
  inherit (config) den;

  # An aspect reached from a host drops its homeManager without error (ADR 0003).
  # Parametric includes are functions: opaque without a context, so not walked.
  # Cycles can only go through named aspects, so anonymous includes are always walked.
  hmPaths = path: item:
    if builtins.isList item
    then lib.concatMap (hmPaths path) item
    else if !builtins.isAttrs item
    then []
    else let
      name = item.name or "<anonymous>";
      here = path ++ [name];
    in
      if item ? name && lib.elem name path
      then []
      else
        lib.optional (item ? homeManager) (lib.concatStringsSep " > " here)
        ++ hmPaths here (item.includes or []);

  # den injects den.default into every kind's schema includes: it also reaches users, so its homeManager is not lost.
  hostSchemaIncludes = builtins.filter (i: (i.name or null) != "default") den.schema.host.includes;

  hostNames = lib.concatMap builtins.attrNames (builtins.attrValues den.hosts);
  offendingPaths = lib.unique (lib.concatMap (host:
    hmPaths [] den.aspects.${host}
    ++ hmPaths [host "schema.host.includes"] hostSchemaIncludes)
  hostNames);
in {
  # Reads den config only: must never force a host toplevel.
  perSystem = {pkgs, ...}: {
    checks.no-hm-in-host =
      if offendingPaths == []
      then pkgs.runCommand "no-hm-in-host" {} "touch $out"
      else throw "aspects with homeManager included by a host (include them from a user instead):\n  ${lib.concatStringsSep "\n  " offendingPaths}";
  };
}
