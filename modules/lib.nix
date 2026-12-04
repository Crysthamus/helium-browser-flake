{ lib }:
let
  inherit (builtins)
    concatStringsSep
    filter
    map
    toString
    ;
  inherit (lib)
    attrNames
    attrValues
    filterAttrs
    foldl'
    mapAttrs
    optional
    optionalAttrs
    recursiveUpdate
    setAttrByPath
    splitString
    unique
    ;

  mkExtension =
    extension:
    {
      enable = true;
      id = null;
      path = null;
      install = true;
      pin = false;
      settings = { };
      toManagedSettings = settings: settings;
    }
    // extension;

  normalizeExtensions =
    extensions: mapAttrs (_: mkExtension) (filterAttrs (_: extension: extension != null) extensions);

  extensionPolicies =
    extensions:
    let
      enabledWithId = filterAttrs (_: extension: extension.enable && extension.id != null) (
        normalizeExtensions extensions
      );

      forcelist = map (extension: extension.id) (
        filter (extension: extension.install && extension.path == null) (attrValues enabledWithId)
      );

      extensionSettings = builtins.listToAttrs (
        map (extension: {
          name = extension.id;
          value = {
            toolbar_pin = if extension.pin then "force_pinned" else "default_unpinned";
          };
        }) (attrValues enabledWithId)
      );

      managed = map (extension: {
        inherit (extension) id;
        policy = extension.toManagedSettings extension.settings;
      }) (attrValues enabledWithId);

      managedPolicies = builtins.listToAttrs (
        map (entry: {
          name = entry.id;
          value = entry.policy;
        }) (filter (entry: entry.policy != { }) managed)
      );
    in
    optionalAttrs (forcelist != [ ]) {
      ExtensionInstallForcelist = forcelist;
    }
    // optionalAttrs (extensionSettings != { }) {
      ExtensionSettings = extensionSettings;
    }
    // optionalAttrs (managedPolicies != { }) {
      "3rdparty" = {
        extensions = managedPolicies;
      };
    };

  mkPolicies =
    {
      extensions ? { },
      extraPolicies ? { },
    }:
    recursiveUpdate (extensionPolicies extensions) extraPolicies;

  loadExtensionFlags =
    extensions:
    let
      paths = unique (
        map (extension: toString extension.path) (
          filter (extension: extension.enable && extension.path != null) (
            attrValues (normalizeExtensions extensions)
          )
        )
      );
    in
    optional (paths != [ ]) "--load-extension=${concatStringsSep "," paths}";

  expandPreferences =
    preferences:
    foldl' (
      expanded: name: recursiveUpdate expanded (setAttrByPath (splitString "." name) preferences.${name})
    ) { } (attrNames preferences);

  toJsonFile = value: builtins.toJSON value + "\n";
in
{
  inherit
    expandPreferences
    loadExtensionFlags
    mkPolicies
    toJsonFile
    ;
}
