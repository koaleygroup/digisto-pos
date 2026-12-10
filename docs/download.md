# Download

Digisto ships as a Linux **AppImage** (x86_64) and a Windows **runnable zip** (x86_64). There is no macOS build in the alpha channel yet.

## Latest release

Download from [GitHub Releases](https://github.com/codeartstudios/digisto-app/releases). Asset names follow:

```text
Digisto-POS-<version>-x86_64.AppImage
Digisto-POS-<version>-windows-x86_64.zip
```

Example URLs (version is injected at site build time):

```text
https://github.com/codeartstudios/digisto-app/releases/download/v0.26.0/Digisto-POS-0.26.0-x86_64.AppImage
https://github.com/codeartstudios/digisto-app/releases/download/v0.26.0/Digisto-POS-0.26.0-windows-x86_64.zip
```

Pre-releases may appear while Digisto is in alpha; the product site advertises the newest release including pre-releases.

## Install steps

### Linux

```sh
curl -LO "https://github.com/codeartstudios/digisto-app/releases/download/v0.26.0/Digisto-POS-0.26.0-x86_64.AppImage"
chmod +x Digisto-POS-0.26.0-x86_64.AppImage
./Digisto-POS-0.26.0-x86_64.AppImage
```

Optional: move the AppImage into `~/Applications` or `/opt` and add a `.desktop` file for your menu.

### Windows

1. Download `Digisto-POS-<version>-windows-x86_64.zip` from Releases.
2. Extract the zip to a folder you can write to.
3. Run `digisto-pos.exe` from that folder (keep the DLLs and `qml/` tree next to the executable).

## Verify the build

Release notes on GitHub list checksums when published. Compare with:

```sh
sha256sum Digisto-POS-0.26.0-x86_64.AppImage
sha256sum Digisto-POS-0.26.0-windows-x86_64.zip
```

## Updates

Download a newer AppImage or Windows zip and replace the old files. Your organisation database is stored under your home / AppData directory, not inside the package, so data survives upgrades.

## Build from source

Developers can compile Digisto with CMake and Qt 6. See the repository README and [Architecture](architecture.md).