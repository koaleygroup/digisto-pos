# Download

Digisto ships as a single **AppImage** for Linux x86_64. There is no Windows or macOS build in the alpha channel yet.

## Latest release

Download from [GitHub Releases](https://github.com/codeartstudios/digisto-app/releases). The asset name follows:

```text
Digisto-POS-<version>-x86_64.AppImage
```

Example URL (version is injected at site build time):

```text
https://github.com/codeartstudios/digisto-app/releases/download/v0.26.0/Digisto-POS-0.26.0-x86_64.AppImage
```

Pre-releases may appear while Digisto is in alpha; the product site advertises the newest release including pre-releases.

## Install steps

```sh
curl -LO "https://github.com/codeartstudios/digisto-app/releases/download/v0.26.0/Digisto-POS-0.26.0-x86_64.AppImage"
chmod +x Digisto-POS-0.26.0-x86_64.AppImage
./Digisto-POS-0.26.0-x86_64.AppImage
```

Optional: move the AppImage into `~/Applications` or `/opt` and add a `.desktop` file for your menu.

## Verify the build

Release notes on GitHub list checksums when published. Compare with:

```sh
sha256sum Digisto-POS-0.26.0-x86_64.AppImage
```

## Updates

Download a newer AppImage and replace the old file. Your organisation database is stored under your home directory, not inside the AppImage, so data survives upgrades.

## Build from source

Developers can compile Digisto with CMake and Qt 6. See the repository README and [Architecture](architecture.md).