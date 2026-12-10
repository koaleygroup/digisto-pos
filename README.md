# Digisto - Efficient POS & Inventory Management

**Powerful. Intuitive. Reliable.**

Digisto is a professional POS (Point of Sale) and inventory management software designed for businesses to efficiently manage sales, stock, and operations. Built with **Qt/C++** and powered by an embedded **MantisBase** backend in combined mode (single process).

![](./docs/images/dashboard.png)

## Features

- **POS System**: Sell products in-store with an intuitive cashier interface.
- **Inventory Management**: Add, view, and manage products and stock supplies.
- **Creditors & Credit Sales**: Approved creditors, repayments tied to sales, and audit trails.
- **Business Administration**: Configure business details, user accounts, and permissions.
- **Dashboard Insights**: Quick view of sales trends, stock levels, and business performance.
- **User-Friendly Interface**: Designed for ease of use with a professional and clean UI.

![](./docs/images/products.png)

## Technology Stack

- **Frontend & Core**: Qt 6 (C++ / QML)
- **Backend/API**: Embedded [MantisBase](https://github.com/) via the `digisto-mb` shared library (scripting disabled in combined mode)
- **Local API**: HTTP on `127.0.0.1` (default port `10453`), with persistent SQLite data under the app data directory

## Combined Mode

On launch, Digisto starts a background MantisBase host (`digisto-mb`) that:

- Creates schema entities (tellers, products, sales, supply, creditors, …)
- Registers custom C++ routes (`/fn/checkout`, `/fn/create-supply`, dashboard, credit)
- Stores data under `QStandardPaths::AppDataLocation` so it survives restarts

Set `DIGISTO_MB_DEV=false` to disable MantisBase dev mode (defaults to enabled when unset).

## Status

🔧 **Currently in Alpha** – Some features may not be fully implemented yet.

Organization onboarding is temporarily disabled; schema/compatibility fields remain where useful.

## Getting Started

The product site, docs, and blog live at [https://digisto.koaleygroup.dev](https://digisto.koaleygroup.dev) (source under `website/` and `docs/`).

```sh
# Download the latest Linux AppImage from GitHub Releases, then:
chmod +x Digisto-POS-*-x86_64.AppImage
./Digisto-POS-*-x86_64.AppImage
```

Local site preview:

```sh
cd website && npm install && npm run dev
```

---

For questions, feedback, or contributions, feel free to reach out or open an issue on GitHub.

---

© 2025 Digisto. All rights reserved.
