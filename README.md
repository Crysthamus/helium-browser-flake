<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./.github/helium-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="./.github/helium-light.svg">
    <img alt="Helium Banner" src="./github/helium-light">
  </picture>

  <b>[Getting started](#quick-start) | [Documentation](https://github.com/crysthamus/helium-browser-flake/wiki/) | [Contributing](CONTRIBUTING.md)</b><br>
  A simple, yet comprehensive nix flake for the Helium browser with DRM support and fully typed settings.
</div>

---

## Quick Start
```sh
nix run github:crysthamus/helium-browser-flake
```
## Features
- Linux (_aarch64_, x86_64) & macOS support (_aarch64_)
- NixOS module, Home Manager module, overlay, package, and app outputs.
- Fully typed browser settings including but not limited to theming, keybindings and profiles.
- Support for store and unpacked extensions.
- Built-in typed settings for the built-in uBlockOrigin.
- DRM support via `widevine` on Linux.


## Installation
Installing the flake is easy, begin by adding the input to your `flake.nix` or home-manager:
```nix
{
  inputs = {
    helium = {
      url = "github:crysthamus/helium-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
}
```
You can then follow along with one of the installation types (or combine them, like in the case of nixos and home-manager) listed below.
#### As a system-wide module
Import the NixOS module and enable programs.helium:

```nix
{
  inputs,
  pkgs,
  ...
}: {
  imports = [ inputs.helium.nixosModules.default ];

  programs.helium = {
    enable = true;
    defaultBrowser = true;
  };
}
```
#### As a home-manager module
Import the Home Manager module and enable programs.helium:

```nix
{
  inputs,
  pkgs,
  ...
}: {
  imports = [ inputs.helium.homeModules.default ];

  programs.helium = {
    enable = true;
    defaultBrowser = true;
  };
}
```
> [!NOTE]
> `home-manager` is unable to set system-wide policies, and therefore
> `extraPolicies`, installing store extensions, and tweaking uBlock settings
> can only happen from the nixos module. You can still use
> it for unpacked extensions, flags and profile preferences.

#### Package-only
You can also use the package directly without the modules, to do so use:
```nix
{
  environment.systemPackages = [
    inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
```
Or expose it through the overlay:

```nix
{
  nixpkgs.overlays = [ inputs.helium.overlays.default ];
  environment.systemPackages = [ pkgs.helium ];
}
```

## LICENSE
This project is licensed under the [GPL-3.0-only License](./LICENSE).
