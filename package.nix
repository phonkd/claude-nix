{ lib
, stdenv
, fetchurl
, dpkg
, autoPatchelfHook
, wrapGAppsHook3
, makeWrapper
, alsa-lib
, at-spi2-atk
, at-spi2-core
, atk
, cairo
, cups
, dbus
, expat
, glib
, gtk3
, libcap_ng
, libdrm
, libnotify
, libsecret
, libseccomp
, libxkbcommon
, mesa
, nspr
, nss
, pango
, systemd
, xdg-utils
, libX11
, libXcomposite
, libXdamage
, libXext
, libXfixes
, libXrandr
, libxcb
}:

let
  version = "1.30096.1";

  sources = {
    x86_64-linux = {
      url = "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_${version}_amd64.deb";
      sha256 = "09e41a20a5b47ea0e5bc226d4fffa77af43ad450c7cbf5e66e56d6e4fd4ad2e9";
    };
    aarch64-linux = {
      url = "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_${version}_arm64.deb";
      sha256 = "16949f5c06387806bd01eb1b2b402af8ed515d37e4ffc6f2d6aae5808af873c8";
    };
  };

  source = sources.${stdenv.hostPlatform.system}
    or (throw "claude-desktop: unsupported system ${stdenv.hostPlatform.system} (only x86_64-linux and aarch64-linux are published)");
in
stdenv.mkDerivation {
  pname = "claude-desktop";
  inherit version;

  src = fetchurl { inherit (source) url sha256; };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    wrapGAppsHook3
    makeWrapper
  ];

  # Runtime shared libraries the bundled Electron/Chromium binaries are
  # linked against (verified with readelf against the upstream .deb).
  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libcap_ng
    libdrm
    libnotify
    libsecret
    libseccomp
    libxkbcommon
    mesa
    nspr
    nss
    pango
    systemd
    libX11
    libXcomposite
    libXdamage
    libXext
    libXfixes
    libXrandr
    libxcb
  ];

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    # dpkg-deb -x insists on restoring the upstream setuid bit on
    # chrome-sandbox and aborts under the Nix build sandbox, which can't
    # grant that. Extract the data tarball with plain tar instead: as a
    # non-root user it silently drops setuid/setgid bits rather than
    # erroring.
    mkdir -p "$TMPDIR/extracted"
    dpkg-deb --fsys-tarfile "$src" | tar -x -C "$TMPDIR/extracted"

    mkdir -p "$out/lib" "$out/share"
    cp -r "$TMPDIR/extracted/usr/lib/claude-desktop" "$out/lib/claude-desktop"
    cp -r "$TMPDIR/extracted/usr/share/applications" "$out/share/applications"
    cp -r "$TMPDIR/extracted/usr/share/icons" "$out/share/icons"

    # The Nix store can't carry a meaningful setuid bit anyway, so the
    # bundled Chromium sandbox helper can never do its job here. Launch
    # Electron with --no-sandbox below instead.
    chmod 0755 "$out/lib/claude-desktop/chrome-sandbox"

    makeWrapper "$out/lib/claude-desktop/claude-desktop" "$out/bin/claude-desktop" \
      --add-flags "--no-sandbox" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ libsecret libnotify ]}" \
      --prefix PATH : "${lib.makeBinPath [ xdg-utils ]}"

    runHook postInstall
  '';

  meta = {
    description = "Desktop application for Claude.ai (Chat, Cowork, and Claude Code)";
    homepage = "https://claude.ai";
    downloadPage = "https://code.claude.com/docs/en/desktop-linux";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    mainProgram = "claude-desktop";
  };
}
