{
  pkgs,
  lib,
  system,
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
// lib.optionalAttrs (isLinux && system == "x86_64-linux") {
  # NixOS VM tests require KVM for the target architecture. Enable them on
  # x86_64-linux, where CI has a KVM-capable runner; cross-architecture checks
  # cannot provide KVM.
  nixos = import ./nixos.nix { inherit pkgs lib self; };
}
// lib.optionalAttrs isLinux {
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
