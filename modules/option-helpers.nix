{ lib }:
let
  inherit (lib)
    mkOption
    types
    ;

  nullable =
    type: description:
    mkOption {
      type = types.nullOr type;
      default = null;
      inherit description;
    };

  nullableEnum = values: nullable (types.enum values);

  section =
    sectionOptions:
    mkOption {
      type = types.submodule { options = sectionOptions; };
      default = { };
      description = "Settings in this section";
    };
in
{
  inherit section;
  nullableBool = nullable types.bool;
  nullableContentSetting = values: nullableEnum ([ "default" ] ++ values);
  inherit nullableEnum;
  nullableIntRange = min: max: nullable (types.ints.between min max);
  nullableNumber = nullable types.number;
  nullableString = nullable types.str;
  nullableStrings = nullable (types.listOf types.str);
  nullableUnsigned = nullable types.ints.unsigned;
  strings =
    description:
    mkOption {
      type = types.listOf types.str;
      default = [ ];
      inherit description;
    };
}
