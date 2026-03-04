{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) getAttrFromPath mkIf mapAttrsToList concatMapStringsSep escapeShellArg;

  modulePath = ["programs" "zen-browser"];
  cfg = getAttrFromPath modulePath config;

  bundleId = "app.zen-browser.zen";

  policies = cfg.policies or null;

  policiesList = mapAttrsToList (key: value: {
    inherit key value;
  }) policies;

  mkPlistItem = item: let
    rendered = builtins.tryEval (lib.generators.toPlist {} item.value);
  in
    if rendered.success
    then {
      key = item.key;
      plist = rendered.value;
    }
    else throw "zen-browser: programs.zen-browser.policies.${item.key} is not plist-serializable on macOS";

  plistItems = map mkPlistItem policiesList;

  defaultsCmds = map (item: "defaults write ${escapeShellArg bundleId} ${escapeShellArg item.key} ${escapeShellArg item.plist}") plistItems;

  hasPolicies = policies != null;
in {
  config = mkIf (cfg.enable && pkgs.stdenv.hostPlatform.isDarwin && hasPolicies) {
    home.activation.zenBrowserPolicies = lib.hm.dag.entryAfter ["writeBoundary"] ''
      run echo "zen-browser: resetting macOS defaults domain ${bundleId} and writing policies..."
      run defaults delete ${escapeShellArg bundleId} || true
      ${concatMapStringsSep "\n" (cmd: "run ${cmd}") defaultsCmds}
    '';
  };
}
