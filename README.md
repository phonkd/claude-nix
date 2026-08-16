# claude-desktop (Nix flake)

Unofficial Nix packaging of the [Claude desktop app](https://code.claude.com/docs/en/desktop-linux)
for Linux (Chat, Cowork, and Claude Code). Anthropic only ships a `.deb` via
an apt repository (Ubuntu 22.04+ / Debian 12+, amd64 or arm64); this flake
downloads that same `.deb`, extracts it, and relinks it against nixpkgs
libraries with `autoPatchelfHook` so it runs unmodified on NixOS or any
Nix-enabled Linux distro.

## Try it without installing

```sh
nix run github:phonkd/claude-nix
```

(or `nix run .` from inside this directory).

## Install

### NixOS (`configuration.nix` with flakes)

```nix
{
  inputs.claude-nix.url = "github:phonkd/claude-nix";

  outputs = { self, nixpkgs, claude-nix, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      # ...
      modules = [
        {
          nixpkgs.config.allowUnfree = true; # proprietary app
          environment.systemPackages = [ claude-nix.packages.x86_64-linux.default ];
        }
        # ...
      ];
    };
  };
}
```

### home-manager

```nix
{
  nixpkgs.config.allowUnfree = true;
  home.packages = [ inputs.claude-nix.packages.${pkgs.system}.default ];
}
```

### Ad-hoc profile install

```sh
nix profile install github:phonkd/claude-nix
```

## What this does

- Fetches `claude-desktop_<version>_<amd64|arm64>.deb` straight from
  `downloads.claude.ai`, pinned by sha256 in `package.nix`.
- Extracts it with `dpkg-deb --fsys-tarfile | tar -x` (plain `dpkg-deb -x`
  tries to restore the upstream setuid bit on the bundled Chromium sandbox
  helper and aborts inside the Nix build sandbox).
- Runs `autoPatchelfHook` to relink every bundled ELF binary (Electron,
  ffmpeg, Vulkan/EGL shims, the native node modules, `virtiofsd`, ...)
  against nixpkgs' glibc/gtk3/nss/etc.
- Installs the `.desktop` entry and icons so the app shows up in your
  launcher, and wraps the binary with `wrapGAppsHook3`.
- Launches with `--no-sandbox`: the Nix store can't carry a meaningful
  setuid bit, so Chromium's own sandboxing helper (`chrome-sandbox`) can
  never do its job here regardless of packaging. This is the same
  trade-off every other unofficial Electron-app Nix packaging makes.

## Updating to a new version

Anthropic doesn't publish signed, versioned release notes for this repo;
bump it by pointing at the newest entry in their apt index:

```sh
curl -s https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages \
  | grep -A6 '^Package: claude-desktop' | tail -20
```

Take the newest `Version:` and `SHA256:` (and the same for
`binary-arm64/Packages`), and update `version`/`sha256` in `package.nix`.

## Troubleshooting

### Google sign-in: browser says continue, nothing happens back in the app

Sign-in finishes in your browser and hands control back to the app via a
`claude://...` deep link. If nothing is registered as the handler for that
URL scheme, the browser has nowhere to send it and the flow silently dies.

NixOS `environment.systemPackages` and home-manager both register desktop
entries (and thus MIME/URL-scheme handlers) automatically as part of
activation. A bare `nix profile install`/`nix run`, however, does not. Fix
it by pointing the scheme at the installed `.desktop` file:

```sh
xdg-mime default com.anthropic.Claude.desktop x-scheme-handler/claude
xdg-mime query default x-scheme-handler/claude   # should print the line above back
```

Then fully quit and relaunch the app (a stale running instance won't pick
up the change) and retry sign-in.

## Caveats

- Beta/unofficial: Anthropic only officially supports the apt repository on
  Ubuntu/Debian. This flake is a community repackaging, not a supported
  distribution channel.
- Runs without Chromium's setuid sandbox (see above).
- Requires `nixpkgs.config.allowUnfree = true` since Claude's desktop app
  is proprietary.
