# Reference APK Analysis

## Availability
**No reference APK was present in the workspace** when checked on 2026-12-22 (searched `~/workspace` for `*.apk` and a `reference/` directory; neither existed). A `reference/apk/` folder has been created in this project for the files to be placed in.

## What will be inspected when provided
- AndroidManifest metadata (package, version, permissions, activities, services, receivers).
- Flutter assets (`assets/flutter_assets/`), asset manifest, fonts, images.
- `libapp.so` strings (UI labels, route names, API hints) — strings only; original Dart source and backend implementation cannot and will not be claimed as recovered.
- Resources (`res/`), app icon/branding (for identification only, not reuse).

## Feature Evidence Table
| Feature/module | Evidence found | Evidence type | Confidence | Further inspection required |
|---|---|---|---|---|
| All modules in FEATURE_INVENTORY.md | Project brief only | Client brief | Medium (scope), Low (detail) | APK inspection + screen walkthrough |

## Rules
- No copying of proprietary source code, branding, or assets.
- Equivalent business functionality, independent implementation.
