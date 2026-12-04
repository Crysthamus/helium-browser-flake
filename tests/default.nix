{
  pkgs,
  lib,
  isLinux,
  isDarwin,
  package,
  self,
  home-manager,
  ...
}:
{
  lib = import ./lib.nix { inherit pkgs lib; };
  settings = import ./settings.nix { inherit pkgs lib; };
  wrapper = import ./wrapper.nix { inherit pkgs lib; };
}
// lib.optionalAttrs isLinux {
  nixos = import ./nixos.nix { inherit pkgs lib self; };
  package = import ./package.nix { inherit pkgs lib package; };
  home-manager = import ./home-manager.nix {
    inherit
      pkgs
      lib
      self
      home-manager
      ;
  };
}
// lib.optionalAttrs isDarwin {
  darwin = import ./darwin.nix {
    inherit
      pkgs
      lib
      self
      home-manager
      ;
  };
}
