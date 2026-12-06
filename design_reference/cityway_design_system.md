---
name: "CityWay"
description: "Modern minimalist design system for CityWay — a personal urban guide, interactive map, and social travel journal for Almaty."
---

## Overview

CityWay is a personal urban guide and social discovery companion designed first for Almaty, combining precise city navigation with curated exploration and travel storytelling. The interface feels calm, airy, and tactile: generous rounded cards float over a cool alabaster canvas in light mode or a deep midnight-navy ground in dark mode, while an electric violet primary (`#6759E8`) anchors actions and a warm apricot accent (`#FFB86B`) highlights discoveries, ratings, and spontaneous "Surprise Me" moments.

The visual language blends **Modern Minimalism** with **Tactile Card Depth**—clean typographic hierarchy, crisp 1px tonal hairlines, and soft ambient elevation that keeps map views, place photography, and route timelines scannable on mobile screens.

## Colors

CityWay preserves its four signature brand colors across both themes: Brand Violet (`#6759E8`), Warm Apricot Accent (`#FFB86B`), Cool Alabaster Light Ground (`#F5F6FA`), and Midnight Navy Dark Ground (`#1B2032`).

- **Brand & Primary:** `#6759E8` drives primary CTAs, active route paths, selected filter chips, and map pins in light mode; in dark mode it lifts to `#8B80FF` for effortless legibility against `#1B2032`.
- **Accent:** `#FFB86B` is reserved for ratings, "Удиви меня" (Surprise Me) highlights, romantic/curated badges, and warm status callouts—always paired with `#1B2032` ink for high contrast.
- **Surfaces:** Light mode pairs `#F5F6FA` canvas with pure `#FFFFFF` elevated cards and `#EFF0FF` violet-tinted containers. Dark mode pairs `#1B2032` canvas with `#242A40` elevated cards and `#161B2D` recessed map/input wells.

```yaml
colors:
  brand-violet: "#6759E8"
  brand-amber: "#FFB86B"
  accent: "#FFB86B"
  on-accent: "#1B2032"
  accent-container: "#FFEEE0"
  on-accent-container: "#492900"
  success: "#1D7A52"
  on-success: "#FFFFFF"
  warning: "#934B00"
  on-warning: "#FFFFFF"
  error: "#BA1A1A"
  on-error: "#FFFFFF"
  light:
    primary: "#6759E8"
    on-primary: "#FFFFFF"
    primary-container: "#E4DFFF"
    on-primary-container: "#150067"
    surface: "#F5F6FA"
    on-surface: "#1B2032"
    surface-container: "#FFFFFF"
    surface-container-low: "#EFF0FF"
    on-surface-variant: "#595E72"
    outline: "#71768C"
    outline-variant: "#DDE1FA"
  dark:
    primary: "#8B80FF"
    on-primary: "#150067"
    primary-container: "#3D28BE"
    on-primary-container: "#E4DFFF"
    surface: "#1B2032"
    on-surface: "#F5F6FA"
    surface-container: "#242A40"
    surface-container-low: "#161B2D"
    on-surface-variant: "#A6AAC2"
    outline: "#8B90A6"
    outline-variant: "#2B3042"
```

## Typography

CityWay pairs **Sofia Sans Condensed** for crisp, architectural headlines with **Mulish** for friendly, highly legible Russian and Latin UI copy, and **Spline Sans Mono** for distances, times, coordinates, and budget figures.

- Use `-mobile` variants (`display-lg-mobile`, `headline-lg-mobile`) on mobile viewports (`390px`).
- Apply `tabular-nums` to all distances (`1.2 км`), walking durations (`14 мин`), ratings (`4.8`), and budget tags (`от 3 500 ₸`).

```yaml
typography:
  display-lg:
    fontFamily: "Sofia Sans Condensed"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 40px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Sofia Sans Condensed"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 32px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Sofia Sans Condensed"
    fontSize: 34px
    fontWeight: 700
    lineHeight: 38px
    letterSpacing: -0.25px
  headline-lg-mobile:
    fontFamily: "Sofia Sans Condensed"
    fontSize: 24px
    fontWeight: 700
    lineHeight: 28px
    letterSpacing: -0.2px
  headline-md:
    fontFamily: "Sofia Sans Condensed"
    fontSize: 22px
    fontWeight: 700
    lineHeight: 26px
    letterSpacing: 0px
  title-lg:
    fontFamily: "Mulish"
    fontSize: 18px
    fontWeight: 700
    lineHeight: 24px
    letterSpacing: 0px
  title-md:
    fontFamily: "Mulish"
    fontSize: 16px
    fontWeight: 700
    lineHeight: 22px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Mulish"
    fontSize: 15px
    fontWeight: 500
    lineHeight: 22px
    letterSpacing: 0px
  body-md:
    fontFamily: "Mulish"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Mulish"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Mulish"
    fontSize: 14px
    fontWeight: 700
    lineHeight: 18px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Mulish"
    fontSize: 12px
    fontWeight: 700
    lineHeight: 16px
    letterSpacing: 0.2px
  label-sm:
    fontFamily: "Mulish"
    fontSize: 11px
    fontWeight: 700
    lineHeight: 14px
    letterSpacing: 0.2px
  mono-md:
    fontFamily: "Spline Sans Mono"
    fontSize: 13px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0px
```

## Layout & Spacing

Mobile screens use a **4-column fluid grid** at `390px` width with `16px` page margins (`page-margin`) and `12px–16px` gutters on a strict `4px` base grid. Interactive map canvases extend edge-to-edge behind floating search bars and rounded bottom sheets, while content cards sit in clean vertical stacks or horizontal snap carousels with `12px` gaps.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 32px
  page-margin: 16px
```

## Elevation & Depth

Hierarchy is built through **Tonal Layers** and **Soft Ambient Shadows**:

- Cards on `#F5F6FA` use `#FFFFFF` (`surface-container`) with a subtle `1px` `#DDE1FA` outline and a soft, violet-tinted ambient shadow (`0 8px 24px rgba(27, 32, 50, 0.06)`).
- Floating map controls (search pill, GPS recenter button, bottom sheet, and bottom tab bar) use higher elevation (`0 12px 32px rgba(27, 32, 50, 0.12)`) so they separate cleanly from map geometry without heavy borders.
- Avoid glassmorphism blur on dense text cards; keep card backgrounds opaque for crisp readability.

## Shapes

Generous, friendly curvature defines CityWay's tactile feel: cards use `16px` (`lg`) or `24px` (`xl`) corners, bottom sheets use `24px` top corners, search bars and filter chips use pill (`9999px`) geometry, and nested thumbnails step down to `12px` (`md`).

```yaml
rounded:
  sm: 6px
  DEFAULT: 12px
  md: 12px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Animations feel fluid, responsive, and unhurried—supporting map panning, sheet expansion, and filter switching without visual noise. Respect `prefers-reduced-motion` and animate only `transform`, `opacity`, and color.

```yaml
motion:
  state-change:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-enter:
    duration: 280ms
    delay: 0ms
    timingFunction: cubic-bezier(0.16, 1, 0.3, 1)
  surface-exit:
    duration: 200ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone:** Warm, local, and inspiring—like a knowledgeable Almaty friend suggesting the best spot nearby.
- **Language & Capitalisation:** Russian UI copy in sentence case (`Найти место или маршрут`, `Удиви меня`, `Места рядом`).
- **Action Labels:** Specific verb-led labels (`Построить маршрут`, `Добавить остановку`, `Открыть подборку`) rather than generic `ОК` or `Далее`.
- **Metrics & Formatting:** Distances in `м` or `км` (`450 м`, `1.4 км`), prices in tenge (`₸`, `до 5 000 ₸`), ratings to one decimal (`4.9`).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Searchbar** → `@components/searchbar.html` — `searchbar-standard`, `searchbar-with-suggestions`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
