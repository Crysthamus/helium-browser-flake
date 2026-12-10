{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  autoPatchelfHook,
  wrapGAppsHook3,
  addDriverRunpath,
  undmg,
  writeShellScript,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  dbus,
  expat,
  glib,
  gsettings-desktop-schemas,
  gtk3,
  libgbm,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  nspr,
  nss,
  pango,
  systemdLibs,
  libGL,
  libpulseaudio,
  libva,
  libxcursor,
  pciutils,
  pipewire,
  vulkan-loader,
  xdg-utils,
  widevine-cdm,
  enableWidevine ? false,
  flags ? [ ],
}:

let
  pname = "helium";
  version = "0.23.1.1";

  sources = {
    x86_64-linux = {
      arch = "x86_64";
      hash = "sha256-LCA5bPq+nVVFA/bHVLfWRuAV2fJgeAsJVl79h2xsV50=";
    };
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-+/csSg0rPhnc0z7wLy6Vhlz/qrqPzNiGrNta7DZlNCc=";
    };
    aarch64-darwin = {
      arch = "arm64";
      hash = "sha256-rMWYX6LRXcb5YFqplCWcWPY/hE2+4Saz/bsfRZyEclU=";
    };
  };

  system = stdenv.hostPlatform.system;
  isLinux = stdenv.hostPlatform.isLinux;
  source = sources.${system} or (throw "helium: this flake does not support ${system}");
  repo = if isLinux then "helium-linux" else "helium-macos";

  src = fetchurl {
    inherit (source) hash;
    url =
      "https://github.com/imputnet/${repo}/releases/download/${version}/"
      + (
        if isLinux then
          "helium-${version}-${source.arch}_linux.tar.xz"
        else
          "helium_${version}_${source.arch}-macos.dmg"
      );
  };

  addFlags = lib.concatMapStringsSep " " (flag: "--add-flag ${lib.escapeShellArg flag}") flags;

  widevineHint = writeShellScript "helium-widevine-hint" ''
    set -f
    set -- ${lib.escapeShellArgs flags} "$@"
    profile="''${HELIUM_CONFIG_HOME:-''${XDG_CONFIG_HOME:-$HOME/.config}}/net.imput.helium"
    while [ "$#" -gt 0 ]; do
      case $1 in
        --user-data-dir=*) profile=''${1#*=} ;;
        --user-data-dir)
          shift
          if [ "$#" -gt 0 ]; then profile="$1"; fi
          ;;
      esac
      shift
    done
    hint="$profile/WidevineCdm/latest-component-updated-widevine-cdm"
    json=${
      lib.escapeShellArg (builtins.toJSON { Path = "${widevine-cdm}/share/google/chrome/WidevineCdm"; })
    }
    [ "$(cat "$hint" 2>/dev/null)" = "$json" ] && exit 0
    mkdir -p "$profile/WidevineCdm" &&
      printf '%s' "$json" > "$hint.$$" &&
      mv -f "$hint.$$" "$hint"
    exit 0
  '';

  meta = {
    description = "Private, fast, and honest web browser based on Chromium";
    homepage = "https://helium.computer";
    changelog = "https://github.com/imputnet/${repo}/releases/tag/${version}";
    license = with lib.licenses; [
      gpl3Only
      bsd3
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = lib.attrNames sources;
    mainProgram = "helium";
  };

  common = {
    inherit
      pname
      version
      src
      meta
      ;
    dontConfigure = true;
    dontBuild = true;
  };

  linux = stdenv.mkDerivation (
    common
    // {
      nativeBuildInputs = [
        autoPatchelfHook
        makeWrapper
        wrapGAppsHook3
      ];

      buildInputs = [
        stdenv.cc.cc.lib
        alsa-lib
        at-spi2-atk
        at-spi2-core
        atk
        cairo
        cups
        dbus
        expat
        glib
        gsettings-desktop-schemas
        gtk3
        libgbm
        libx11
        libxcb
        libxcomposite
        libxdamage
        libxext
        libxfixes
        libxkbcommon
        libxrandr
        nspr
        nss
        pango
        (lib.getLib systemdLibs)
      ];

      runtimeDependencies = map lib.getLib [
        gtk3
        libGL
        libpulseaudio
        libva
        libxcursor
        pciutils
        pipewire
      ];

      appendRunpaths = [ "${placeholder "out"}/opt/helium" ];

      dontPatchELF = true;
      dontStrip = true;
      dontWrapGApps = true;

      installPhase = ''
        runHook preInstall

        mkdir -p $out/opt/helium $out/bin
        cp -r . $out/opt/helium
        cd $out/opt/helium

        rm -f libqt5_shim.so libqt6_shim.so
        rm -f libvulkan.so.1
        ln -s ${lib.getLib vulkan-loader}/lib/libvulkan.so.1 libvulkan.so.1

        install -Dm644 helium.desktop $out/share/applications/helium.desktop
        substituteInPlace $out/share/applications/helium.desktop \
          --replace-fail 'Exec=helium' "Exec=$out/bin/helium"

        install -Dm644 product_logo_256.png \
          $out/share/icons/hicolor/256x256/apps/helium.png

        runHook postInstall
      '';

      postFixup = ''
        makeWrapper $out/opt/helium/helium $out/bin/.helium-wrapped \
          "''${gappsWrapperArgs[@]}" \
          --prefix PATH : ${lib.makeBinPath [ xdg-utils ]} \
          --prefix XDG_DATA_DIRS : ${addDriverRunpath.driverLink}/share \
          --set-default CHROME_DESKTOP helium.desktop \
          --set CHROME_VERSION_EXTRA Nix \
          ${addFlags}

        cat > $out/bin/helium <<'EOF'
        #!${stdenv.shell}
        set -e
        ${lib.optionalString enableWidevine ''"${widevineHint}" "$@" || echo "helium: could not write the Widevine hint" >&2''}
        exec "${placeholder "out"}/bin/.helium-wrapped" "$@"
        EOF
        chmod +x $out/bin/helium
      '';

      doInstallCheck = true;
      installCheckPhase = ''
        runHook preInstallCheck
        HOME=$(mktemp -d) $out/opt/helium/helium --version
        runHook postInstallCheck
      '';

      passthru = {
        policyDir = "/etc/chromium/policies/managed";
        desktopFileName = "helium.desktop";
        inherit enableWidevine;
      };
    }
  );

  darwin = stdenv.mkDerivation (
    common
    // {
      nativeBuildInputs = [
        undmg
        makeWrapper
      ];

      sourceRoot = ".";
      dontFixup = true;

      installPhase = ''
        runHook preInstall

        mkdir -p $out/Applications $out/bin
        cp -R Helium.app $out/Applications/
        makeWrapper $out/Applications/Helium.app/Contents/MacOS/Helium $out/bin/helium \
          --set CHROME_VERSION_EXTRA Nix \
          ${addFlags}

        runHook postInstall
      '';
    }
  );
in
lib.warnIf (enableWidevine && !isLinux) "helium: enableWidevine has no effect on macOS :(" (
  if isLinux then linux else darwin
)
