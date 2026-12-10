# Getting started

Digisto runs as a native Linux desktop app. This guide walks through downloading the AppImage, creating the owner account, and opening the till for the first time.

## What you need

- A 64-bit Linux distribution with a recent glibc (Ubuntu 24.04+, recent Fedora, and similar work well)
- An x86_64 machine with a display and keyboard
- Network is optional after download; sales data is stored locally

## Download and run

1. Grab the latest **Digisto-POS-** AppImage from [GitHub Releases](https://github.com/codeartstudios/digisto-app/releases).
2. Make it executable and run it:

```sh
chmod +x Digisto-POS-0.26.0-x86_64.AppImage
./Digisto-POS-0.26.0-x86_64.AppImage
```

The site build rewrites version numbers in docs to match the latest release; see [Download](download.md) for the current file name.

## First launch

The first sign-in creates the **owner** account. After that, staff and admins use their own accounts—see [Staff](staff.md).

From the dashboard you can open:

- **Till** — ring up sales
- **Stock** — manage products and supplies
- **Books** — review sales history
- **Clients** — credit customers
- **Staff** — people who can sign in
- **Settings** — from the Help menu or settings entry

![Dashboard with sales overview](images/dashboard.png)

Digisto is currently in **alpha**. Some features may still be incomplete; check release notes when you update.

## Next steps

- Read [Till](till.md) for counter sales
- Configure [Staff](staff.md) if more than one person uses the till
- See [Architecture](architecture.md) if you are building from source
