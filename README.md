<div align="center">

<br />

<img src="./assets/images/bee2bix-logo.png" alt="Bee2Bix — B2B Wholesale & Shop Companion Mobile App" width="280" />

<h3>Bee2Bix Shop — Retail Shop Owner Mobile App</h3>

<p>
  <strong>Order Wholesale. Sync Shelf Stock Automatically. Bill Customers Faster with Smart POS.</strong><br />
  Official Flutter Mobile Companion for Retail Shop Owners on the Bee2Bix B2B Wholesale Platform.
</p>

<p>
  <a href="https://bee2bix.onrender.com/" target="_blank">
    <img src="https://img.shields.io/badge/Live_API-bee2bix.onrender.com-F5B942?style=for-the-badge&logo=render&logoColor=142B3B" alt="Live API — bee2bix.onrender.com" />
  </a>
  <a href="https://bee2bix.vercel.app/" target="_blank">
    <img src="https://img.shields.io/badge/Marketing_Web-bee2bix.vercel.app-142B3B?style=for-the-badge&logo=vercel&logoColor=F5B942" alt="Marketing Web — bee2bix.vercel.app" />
  </a>
</p>

<p>
  <img src="https://img.shields.io/badge/Flutter-Cross--Platform-142B3B?style=for-the-badge&logo=flutter&logoColor=F5B942" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.x-142B3B?style=for-the-badge&logo=dart&logoColor=F5B942" alt="Dart 3" />
  <img src="https://img.shields.io/badge/Auth-Laravel_Sanctum_Bearer-F5B942?style=for-the-badge&logo=laravel&logoColor=142B3B" alt="Laravel Sanctum" />
  <img src="https://img.shields.io/badge/API-REST_v1-F5B942?style=for-the-badge&logoColor=142B3B" alt="REST API v1" />
  <img src="https://img.shields.io/badge/Targets-Android_%7C_iOS_%7C_Web-142B3B?style=for-the-badge&logoColor=F5B942" alt="Android iOS Web" />
</p>

<p>
  <a href="#-about-bee2bix-shop">About</a> •
  <a href="#-app-screenshots">Screenshots</a> •
  <a href="#-mobile-workflow">Workflow</a> •
  <a href="#-5-tab-portal-experience">Features</a> •
  <a href="#-rest-api-v1-integration">API Map</a> •
  <a href="#-design-system">Design System</a> •
  <a href="#-project-structure">Structure</a> •
  <a href="#-getting-started">Getting Started</a>
</p>

<br />

<img src="./assets/images/landing-hero.png" alt="Bee2Bix Shop Mobile App Showcase" width="420" />

</div>

---

## 🐝 About Bee2Bix Shop

**Bee2Bix Shop** is the dedicated **Flutter Mobile Application** for Retail Shop Owners connected to wholesale distributors on the **Bee2Bix B2B Wholesale & Inventory Platform**.

Built directly on top of the **Bee2Bix Core REST API v1** (Laravel 12 + Sanctum + TiDB Cloud + Cloudinary), it brings the entire web Shop Owner Portal into a fast, pocket-ready mobile experience:

- 🛍️ **Multi-Distributor Wholesale Ordering** — Switch between all approved distributors linked to your shop email, browse live stock & discounts, and add **both single units and packaging (Cases / Boxes / Bundles)** to cart.
- 🛡️ **Live Credit Limit Guard & 1-Click Re-order** — Check available credit before checkout, place COD or Credit orders, and repeat previous wholesale orders in one tap.
- 🚚 **Incoming Delivery Alerts & OTP Confirmation** — Live delivery pulse notifications with OTP display and one-tap **Mark as Received** that automatically syncs received goods into your shop shelf inventory.
- 📦 **Unified FIFO Shelf Stock (`My Stock`)** — Auto-merges identical barcode items across multiple distributors, tracks FIFO cost batches, edits retail MRP & discounts, and configures **Loose / Sub-Unit Selling** (e.g., `Panadol Card → 12 Tablets`, `1 kg → 1000 g`).
- 🧾 **Counter POS Billing & Sales Lookup** — Bill walk-in customers right from the phone with base + sub-unit buttons on the same bill, editable prices & per-item discounts, Cash/Card/Bank/Credit payments, receipt lookup, and Void & Auto-Restock.
- 💰 **Payments, Slips & Shop Accounts** — Upload bank transfer slips from your gallery, analyze All / Distributor-wise Order Payments Summary, log operating expenses, view Shop P&L, and settle walk-in customer credit dues.

### Bee2Bix Platform Ecosystem

| Application | Stack | Purpose | Live URL |
| :--- | :--- | :--- | :--- |
| **Marketing Web** | Next.js 14, TypeScript, Tailwind | Public showcase & distributor onboarding intake | [bee2bix.vercel.app](https://bee2bix.vercel.app/) |
| **B2B Core Platform & API** | Laravel 12, Filament 5, Sanctum, TiDB, Cloudinary | Super Admin, Distributor, Sales Rep, Web Shop Portal & REST API v1 | [bee2bix.onrender.com](https://bee2bix.onrender.com/) |
| **Shop Mobile App *(This Repo)*** | Flutter, Dart 3, Google Fonts, HTTP | Native mobile portal for Retail Shop Owners | Android / iOS / Web |

---

## 📸 App Screenshots

<div align="center">

| Landing UI | Login UI | Shop UI |
| :---: | :---: | :---: |
| <img src="./docs/screenshots/landing-ui.jpg" alt="Bee2Bix Shop Landing UI" width="240" /> | <img src="./docs/screenshots/login-ui.jpg" alt="Bee2Bix Shop Login UI" width="240" /> | <img src="./docs/screenshots/shop-ui.jpg" alt="Bee2Bix Shop Owner Portal UI" width="240" /> |
| *Welcome screen with wholesale & POS highlights* | *Shop Owner Sanctum login & API status* | *Shop Dashboard KPIs, Quick Actions & POS trend* |

</div>

---

## 🔄 Mobile Workflow

```mermaid
flowchart LR
    A["01. Landing & Login<br/>(Sanctum Shop Owner Auth)"] --> B["02. Browse & Order<br/>(Units + Packs & Credit Guard)"]
    B --> C["03. Delivery & OTP<br/>(Live Pulse & Mark Received)"]
    C --> D["04. Auto FIFO Stock<br/>(Retail MRP, Sub-Units & Merge)"]
    D --> E["05. Counter POS & P&L<br/>(Billing, Slips & Accounts)"]
```

---

## 📱 5-Tab Portal Experience

Designed around an ergonomic **5-tab Bottom Navigation Bar** tailored for daily retail counter operations:

| Tab | Screen | Key Capabilities |
| :---: | :--- | :--- |
| **1. Home** | `DashboardTab` | Incoming Wholesale Deliveries Today banner with OTP, Quick Actions (`POS Bill`, `Order`, `Pay Slip`, `Accounts`), 2×2 executive KPIs (Today's POS Sales & Profit, Available Credit, Shelf SKUs, Month Net Profit), Connected Distributors strip, Low Stock Watchlist, Recent Orders with **1-Click Re-order**, and Recent POS Bills. |
| **2. Order** | `CatalogOrderTab` | Connected Distributor switcher with live credit bar, category & search filters, **Dual Units + Packaging** stepper sheet (e.g., `5 Units + 2 Cases`), live cart badge, and COD / Credit checkout with Credit Limit warning. |
| **3. Stock** | `MyStockTab` | Shelf SKU & FIFO stock value KPIs, filter chips (`All`, `Low Stock`, `Multi-Distributor`, `No Barcode`), **Stock Out / Movement**, **Edit Price / Discount / Sub-Unit**, **Merge Duplicate Products**, **FIFO Batches & History**, and quick Re-order from best-price distributor. |
| **4. POS** | `PosTab` | Segmented **POS Billing** & **Sales & Lookup** workspace. Fast 2-column product grid with `+ Base` & `+ Sub-Unit` buttons, editable unit price & per-item discount, bill discount, Cash/Card/Bank/Credit checkout, change calculator, instant Receipt dialog, Bill Barcode lookup, and **Void & Auto-Restock**. |
| **5. More** | `MoreHubTab` | Grouped hub launching **My Wholesale Orders**, **Payments & Bank Slips** (with gallery image upload), **Order Payments Summary** (All / Distributor-wise + period filters), **Returns & Claims**, **Shop Accounts, P&L & Customer Credits**, **My Shop Profile & Password**, and **Sign Out**. |

---

## 🔌 REST API v1 Integration

Connected by default to **`https://bee2bix.onrender.com/api/v1`** (with an optional server URL toggle on the Login screen for local/staging environments and automatic Render cold-start retry).

| Module | Endpoints Used |
| :--- | :--- |
| **Authentication** | `POST /auth/login`, `GET /auth/me`, `POST /auth/logout` |
| **Dashboard & Alerts** | `GET /shop/overview`, `GET /shop/deliveries-pulse` |
| **Wholesale Catalog & Orders** | `GET /shop/distributors/{id}/catalog`, `GET /shop/orders`, `POST /shop/orders`, `POST /shop/orders/{id}/confirm-received`, `POST /shop/orders/{id}/cancel` |
| **Payments & Returns** | `GET /shop/payments`, `POST /shop/payments` *(multipart)*, `GET /shop/order-payments-summary`, `GET /shop/returns`, `POST /shop/returns` |
| **My Stock (FIFO)** | `GET /shop/stock`, `PATCH /shop/stock/{id}`, `POST /shop/stock/{id}/movement`, `POST /shop/stock/merge` |
| **POS & Accounts** | `GET /shop/pos/products`, `POST /shop/pos/sales`, `GET /shop/pos/sales`, `GET /shop/pos/sales/lookup`, `POST /shop/pos/sales/{id}/void`, `GET /shop/pos/credits`, `POST /shop/pos/sales/{id}/settle-credit`, `GET /shop/accounts`, `POST /shop/accounts/expenses`, `DELETE /shop/accounts/expenses/{id}` |
| **Shop Profile** | `GET /shop/profile`, `POST /shop/profile` *(multipart)*, `POST /shop/profile/password` |

---

## 🎨 Design System

Consistent across **Marketing Web**, **B2B Web System**, and **Shop Mobile App**:

### Color Palette — Navy & Honey

| Swatch | Token | Hex | Usage |
| :---: | :--- | :---: | :--- |
| ![#142B3B](https://img.shields.io/badge/%20-142B3B?style=flat-square&color=142B3B) | `BeeColors.navy` | `#142B3B` | Primary brand identity, headers, primary CTAs, bottom nav highlights |
| ![#1E3F56](https://img.shields.io/badge/%20-1E3F56?style=flat-square&color=1E3F56) | `BeeColors.navyLight` | `#1E3F56` | Gradient accents, secondary interactive elements |
| ![#F5B942](https://img.shields.io/badge/%20-F5B942?style=flat-square&color=F5B942) | `BeeColors.honey` | `#F5B942` | Signature accent badges, CTA highlights, sub-unit POS buttons |
| ![#D99C24](https://img.shields.io/badge/%20-D99C24?style=flat-square&color=D99C24) | `BeeColors.honeyDark` | `#D99C24` | Highlighted text, active SKU codes, pack pricing |
| ![#EAF0F3](https://img.shields.io/badge/%20-EAF0F3?style=flat-square&color=EAF0F3) | `BeeColors.lightGrey` | `#EAF0F3` | Hero mesh backdrop, subtle chips & dividers |
| ![#F4F7F9](https://img.shields.io/badge/%20-F4F7F9?style=flat-square&color=F4F7F9) | `BeeColors.surface` | `#F4F7F9` | Clean app scaffold & card surface contrast |
| ![#047857](https://img.shields.io/badge/%20-047857?style=flat-square&color=047857) | `BeeColors.emerald` | `#047857` | In-stock indicators, profit margins, settled payments |
| ![#BE123C](https://img.shields.io/badge/%20-BE123C?style=flat-square&color=BE123C) | `BeeColors.rose` | `#BE123C` | Low/out-of-stock warnings, voids, credit limit alerts |

### Typography (`google_fonts`)

- **Headings & KPIs**: `Saira` (Bold / ExtraBold)
- **Body & UI Copy**: `Lexend` (Regular / Medium / SemiBold)

---

## 📂 Project Structure

```text
bee2bix_shop_mobile_app/
├── assets/
│   └── images/
│       ├── bee2bix-logo.png          # Official Bee2Bix brand logo
│       └── landing-hero.png          # Landing page showcase illustration
├── docs/
│   └── screenshots/
│       ├── landing-ui.jpg            # Landing UI screenshot
│       ├── login-ui.jpg              # Login UI screenshot
│       └── shop-ui.jpg               # Shop Owner Portal UI screenshot
├── lib/
│   ├── main.dart                     # App bootstrap, splash & auth routing
│   ├── core/
│   │   ├── api/bee2bix_api.dart      # Sanctum REST API v1 client + multipart uploads
│   │   ├── auth/auth_controller.dart # Persisted token & Shop Owner session state
│   │   ├── theme/bee2bix_theme.dart  # BeeColors, BeeTypography & Material 3 theme
│   │   └── utils/formatters.dart     # LKR currency, qty, status badges & JSON helpers
│   ├── widgets/
│   │   └── bee2bix_widgets.dart      # BeeCard, KpiTile, StatusBadge, Avatar, Snackbars
│   └── screens/
│       ├── landing/landing_screen.dart
│       ├── auth/login_screen.dart
│       ├── shell/shop_shell.dart     # 5-tab Bottom Navigation + live delivery pulse
│       ├── dashboard/dashboard_tab.dart
│       ├── order/catalog_order_tab.dart
│       ├── stock/my_stock_tab.dart
│       ├── pos/pos_tab.dart
│       └── more/
│           ├── more_hub_tab.dart
│           ├── orders_screen.dart
│           ├── payments_screen.dart
│           ├── order_payments_summary_screen.dart
│           ├── returns_screen.dart
│           ├── accounts_screen.dart
│           └── profile_screen.dart
└── test/
    └── widget_test.dart              # Landing → Login navigation widget tests
```

---

## 🚀 Getting Started

### Prerequisites

- **Flutter SDK** (`>= 3.24` / Dart `>= 3.10`)
- Android Studio / Xcode (for mobile emulators) or Chrome (for web preview)
- A registered **Shop Owner** account created by a distributor on Bee2Bix

### 1. Clone & Install Dependencies

```bash
git clone https://github.com/widushan/Bee2bix-Shop-Mobile-App.git
cd Bee2bix-Shop-Mobile-App
flutter pub get
```

### 2. Run the App

```bash
# Run on connected Android / iOS device or emulator
flutter run

# Preview on Chrome Web (uses CORS-allowed port 3000)
flutter run -d chrome --web-port=3000
```

> **Windows Tip:** If building for Windows desktop with plugins, enable **Developer Mode** in Windows Settings (`start ms-settings:developers`) so Flutter can create plugin symlinks.

### 3. Run Tests & Static Analysis

```bash
flutter test
flutter analyze
```

### 4. Build Release Android APK

```bash
flutter build apk --release
```

---

<div align="center">

Built with ❤️ by **[PASINDU K.W](https://pasindu-widushan.vercel.app/)** for the **Bee2Bix B2B Wholesale & Inventory Platform**.<br />
<sub>© 2026 Bee2Bix. All rights reserved.</sub>

</div>
