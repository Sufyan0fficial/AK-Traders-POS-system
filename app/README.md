# Multi Business POS — Flutter App

Android-first Flutter client for the Multi-Business POS & Inventory
Management System. Talks to the Node/Express backend (`../backend`) over
the REST contract in `../docs/API_DOCUMENTATION.md` (base `/api/v1`,
Bearer JWT, `X-Business-Id` tenant header).

## ⚠️ Build status — read first

This source was **written by hand in an environment without Flutter/Dart
installed, so it has NOT been compiled or run yet.** Expect to fix small
issues on first `flutter run` (and please report them back). The
`android/` folder contains minimal hand-written config
(manifest, gradle files, MainActivity) — it lacks generated files such as
launcher icons (`@mipmap/ic_launcher`), the Gradle wrapper, and
`local.properties`. The reliable way to regenerate platform folders:

```bash
cd app
flutter create --platforms=android --project-name multi_business_pos .
flutter pub get
```

`flutter create` in an existing project regenerates missing platform
files without touching `lib/` or `pubspec.yaml` (it may overwrite
`android/` config with defaults — re-check the app label / applicationId
`com.multibusiness.pos` afterwards if that matters).

## Setup & run

Prerequisites: Flutter SDK ≥ 3.19 (Dart ≥ 3.3), Android SDK/emulator or a
physical Android device, and the backend running (see `../backend`).

```bash
cd app
flutter pub get

# Android emulator (backend on your machine, port 3000) — default config:
flutter run

# Physical device / different backend host:
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000/api/v1

# Release APK:
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com/api/v1
```

API base URL is configured in `lib/core/config.dart`
(default `http://10.0.2.2:3000/api/v1`, the emulator's host loopback).
Cleartext HTTP is enabled in the manifest for local development; use
HTTPS in production.

## What's implemented

- Auth: login, register, forgot password; session restore on launch;
  multi-device login (tokens per device, data restored from cloud).
- Businesses: create (name/type/currency), select, switch; selected
  business persisted and sent as `X-Business-Id`.
- Dashboard: KPI cards from `GET /reports/dashboard` (graceful fallback
  if unavailable) + recent sales.
- POS: product grid + search, cart with quantities, checkout sheet
  (customer picker, discount, tax, paid, due/change; due requires a
  customer).
- Inventory: product list/search, add/edit/delete (name, SKU, barcode,
  cost/sale price, tax rate).
- Customers: list/search, add, ledger view, due collection.
- More: account/business summary, switch business, sales history,
  logout; unbuilt modules shown honestly as "Planned".
- Every screen has loading / empty / error-with-retry states; success
  and error snackbars. Money is integer minor units end-to-end
  (`lib/core/utils/money.dart`).

## Structure

```
lib/
  main.dart, app.dart        # entry + phase routing (login/business/home)
  core/
    config.dart              # API base URL
    theme/app_theme.dart     # design tokens + light theme
    api/api_client.dart      # HTTP, JWT storage, X-Business-Id, errors
    models/models.dart       # User, Business, Product, Customer, Sale...
    services/services.dart   # auth/business/catalog/sales/customers
    state/app_state.dart     # provider ChangeNotifier (session+business)
    utils/money.dart         # minor-units formatting/parsing
  shared/widgets/widgets.dart# design-system components
  features/                  # auth, business, dashboard, pos, inventory,
                             # customers, more, shell (bottom nav)
```

State management: **provider** (single `AppState` ChangeNotifier for
session/business; screens fetch their own data via services).

## Not yet implemented

Purchases/suppliers, accounting, HRM/payroll, reports screens,
warehouses/transfers UI, barcode scanning, receipt/PDF printing,
notifications, AI assistant, online store, production, assets, warranty,
quotations — see `../docs/FEATURE_INVENTORY.md`. No subscription or
premium locks anywhere, per project requirements.
