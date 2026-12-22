# UI/UX Specification & Design System (Preliminary)

To be refined against the reference app's workflows once the APK/screens are available. No screens implemented yet.

## Design Tokens (centralized in Flutter theme)
- **Color**: primary (brand), secondary, surface, background, error, success, warning; semantic tokens only — no hardcoded hex in widgets.
- **Typography**: single font family; scale — display/headline/title/body/label; tabular numerals for money.
- **Spacing**: 4-pt grid (4/8/12/16/24/32); consistent screen padding 16.
- **Shape**: radius scale 8/12/16; elevation minimal, borders preferred.
- **Icons**: one icon set, consistent size/weight.

## Reusable Components
App scaffold + bottom navigation, POS cart panel, product tile, list row, search bar, filter chips, form fields (text, dropdown, date, money, quantity stepper), primary/secondary/destructive buttons, bottom sheets, dialogs, empty state, error state with retry, loading shimmer, success snackbar/toast, KPI card, ledger table.

## Navigation (proposed)
Bottom tabs: Dashboard · POS · Inventory · More (Sales, Purchases, Customers, Suppliers, Accounting, HRM, Reports, Settings). Business switcher in app bar/drawer. Store/warehouse context selector where relevant.

## Screen States (mandatory for every screen)
Loading, empty, error (with retry), success feedback; form validation inline; destructive actions confirmed.

## Accessibility & Layout
Min touch target 48dp, scalable text, sufficient contrast, responsive phone/tablet layouts (POS two-pane on wide screens), minimal taps for checkout flow.
