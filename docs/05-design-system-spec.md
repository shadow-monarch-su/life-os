# Life OS — Phase 3 Design System Specification

> **Document Role:** Canonical UI/UX Design System specification, component catalog, screen rules, and responsive layout contract implementing Section 10 & the 4 user-approved visual mockups.
>
> **Last Updated:** 2026-12-22

---

## 1. Visual Identity & Restraint Rules

- **Design Language:** Apple-inspired iOS Liquid Glass adapted natively for **Android** and **Windows desktop**.
- **Brand Mark:** Rounded blue squircle (`#2196FF` → `#0062D6`, corner radius `28%`) enclosing a white smooth pulse/wave ribbon ([`LifeOsLogoMark`](../lib/core/design_system/components/life_os_logo.dart)).
- **Atmospheric Hero Backdrop:** Vector-painted mountain silhouette horizon behind the Dashboard header ([`AtmosphericMountainBackdrop`](../lib/core/design_system/components/atmospheric_backdrop.dart)) — cool misty dawn ridges fading into `#F2F2F7` in Light mode, and deep midnight slate ridges with a restrained warm dusk horizon fading into `#090B10` in Dark mode.
- **Anti-Patterns Forbidden:**
  - Never stack nested `BackdropFilter` blur layers.
  - Never apply heavy translucent glass to dense scrolling content cards.
  - Never use neon purple glows, harsh electric blue borders, or stretched mobile layouts on desktop monitors.

---

## 2. Color Tokens

| Semantic Token | Light Mode | Dark Mode | Usage |
|---|---|---|---|
| `background` | `#F2F2F7` | `#090B10` | Base scaffold canvas |
| `surface` | `#FFFFFF` | `#191D27` | Primary content cards (quiet standard material) |
| `elevatedSurface` | `#FAFAFC` | `#242A37` | Elevated sheets, inputs, secondary surfaces |
| `secondarySurface` | `#E5E5EA` | `#2C3345` | Progress tracks, subtle pills |
| `textPrimary` | `#1C1C1E` | `#F5F5F7` | Titles, headings, primary copy |
| `textSecondary` | `#636366` | `#AEB4C0` | Subtitles, metadata, inactive icons |
| `accent` | `#007AFF` | `#0A84FF` | Primary actions, active tabs, task progress |
| `emerald` | `#34C759` | `#30D158` | Goal progress, low priority, published badges |
| `amber` | `#FF9F0A` | `#FFD60A` | Medium priority, warning states |
| `red` | `#FF3B30` | `#FF453A` | High priority, destructive confirmations |

---

## 3. Identical Light & Dark Geometry (4 dp Grid)

| Token | Value | Implementation |
|---|---|---|
| Base grid unit | `4 dp` | `LifeOsSpacing.unit` |
| Screen horizontal margin | `20 dp` | `LifeOsSpacing.screenMargin` |
| Section vertical gap | `24 dp` | `LifeOsSpacing.sectionGap` |
| Card padding | `16 dp` | `LifeOsSpacing.cardPadding` |
| Main card corner radius | `22 dp` | `LifeOsRadii.mainCard` |
| Secondary card / shortcut tile radius | `16 dp` | `LifeOsRadii.secondaryCard` |
| Small control / input radius | `12 dp` | `LifeOsRadii.smallControl` |
| Floating navigation radius | `32 dp` | `LifeOsRadii.navigation` |
| Primary CTA button height | `50 dp` | `LifeOsSpacing.buttonHeight` |
| Secondary button / circular icon button | `44 dp` | `LifeOsSpacing.iconButtonSize` (enforces 44×44dp minimum touch target) |
| Floating `+` FAB diameter | `56 dp` | `LifeOsSpacing.fabSize` |
| Mobile floating bottom nav | `68 dp + safe area` | `LifeOsSpacing.bottomNavHeight` |
| Checkbox / Switch / Segmented control | `24 dp` / `52×32 dp` / `38 dp` | `LifeOsControls` |

---

## 4. Typography & Iconography

- **Typeface:** Bundled offline **Inter Variable** (`assets/fonts/Inter-Variable.ttf`, OFL-1.1). Supports OS accessibility text scaling automatically (`1.0x` through `2.0x+`) and tabular figures (`FontFeature.tabularFigures()`) on percentages, counts, and timers.
- **Hierarchy:** Large Title `34 sp Semibold`, Title `28 sp Semibold`, Section Title `22 sp Semibold`, Card Title `17 sp Semibold`, Body `16 sp Regular`, Secondary `14 sp Regular`, Caption `12 sp Medium`.
- **Icons:** Exclusively **`lucide_icons_flutter`** (`24 dp` default, consistent rounded optical stroke, monochrome by default, accent color on selected/primary states).

---

## 5. Liquid Glass Material Tiers & Performance Budget

| Tier | Blur Sigma | Permitted Surfaces |
|---|---|---|
| `LiquidGlassVariant.navigation` | `24 dp` | Mobile floating bottom capsule, Windows collapsible rail |
| `LiquidGlassVariant.control` | `18 dp` | Segmented pills, circular icon buttons, secondary pills |
| `LiquidGlassVariant.shortcut` | `18 dp` | Hero shortcut tiles over atmospheric backdrop |
| `LiquidGlassVariant.overlay` | `26 dp` | Quick Note sheet, command palette, popovers |

When **Reduce Transparency** (in-app performance mode) or OS **High Contrast** (`MediaQuery.highContrastOf`) is active, [`LiquidGlassSurface`](../lib/core/design_system/components/liquid_glass_surface.dart) cleanly omits `BackdropFilter` and renders an adaptive elevated surface with the exact same specular border and geometry.

---

## 6. Motion System

- Press feedback: `140 ms` (`0.97` tactile scale, `Curves.easeOutCubic`).
- Screen/rail transitions: `240 ms`.
- Progress ring/bar animations: `380 ms`.
- Accessibility: `LifeOsMotion.effectiveDuration` automatically collapses animations to `Duration.zero` when OS Reduced Motion (`MediaQuery.disableAnimationsOf`) is enabled.

---

## 7. Responsive Layout Rules (Android vs. Windows)

| Breakpoint | Layout Class | Navigation Pattern | Content Layout |
|---|---|---|---|
| `< 720 dp` | `mobile` (Android phone) | Detached Floating Liquid Glass Bottom Capsule (`68dp + safe area`) with center `56dp` blue `+` FAB | Single-column scroll, `20dp` side margins, 4-tile shortcut strip, 2-col compact summary cards |
| `720–1099 dp` | `tablet` | Collapsible Floating Liquid Glass Rail (default collapsed `78dp`, expandable `260dp`) | Multi-column responsive cards |
| `>= 1100 dp` | `desktop` (Windows) | Collapsible Floating Liquid Glass Sidebar (`260dp` expanded) with `Ctrl+K` Search pill, `+ Quick Capture`, Pinned & Grouped sections | Centered `maxWidth: 1240dp` multi-column workspace grids, master-detail split panes, keyboard shortcuts |
