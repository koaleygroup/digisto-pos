# Architecture

Digisto is a **Qt 6** desktop application (C++ and QML) with an embedded **MantisBase** backend in combined mode—one process, local data, no separate server to install.

## Stack

- **Frontend & core**: Qt 6 (C++ / QML)
- **Backend / API**: Embedded MantisBase via the `digisto-mb` shared library
- **Local API**: HTTP on `127.0.0.1` (default port `10453`)
- **Storage**: SQLite under the app data directory (`QStandardPaths::AppDataLocation`), so data survives restarts

## Combined mode

On launch, Digisto starts a background MantisBase host (`digisto-mb`) that:

- Creates schema entities (tellers, products, sales, supply, creditors, and related tables)
- Registers custom C++ routes (`/fn/checkout`, `/fn/create-supply`, dashboard, credit, and others)
- Keeps data on disk under the app data location

Set `DIGISTO_MB_DEV=false` to disable MantisBase dev mode (it defaults to enabled when unset).

## Repository layout

- `src/` — application controller, printing, requests, config
- `ui/` — QML views, controls, and popups
- `digisto-mb/` — MantisBase host, schema, commerce routes
- `docs/` — documentation (also rendered at [digisto.app/docs](https://digisto.app/docs))
- `website/` — marketing site, docs renderer, and blog
- `packaging/` — Linux AppImage and Windows windeployqt packaging scripts

Version constants live in `src/config.hpp` (`DIGISTO_VERSION`), generated from CMake.

## Releases

GitHub Actions build the Linux AppImage and a Windows runnable zip on tagged releases. Asset names follow `Digisto-POS-<semver>-x86_64.AppImage` and `Digisto-POS-<semver>-windows-x86_64.zip`. Pre-release tags (for example `-beta.N`) publish to the same Releases page during alpha.

## Contributing

Issues and pull requests are welcome at [github.com/codeartstudios/digisto-app](https://github.com/codeartstudios/digisto-app). See the repository README for build prerequisites (Qt 6, CMake, compiler toolchain).
