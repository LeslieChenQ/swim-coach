---
name: 青橙私教 (QingCheng Swim)
description: Adaptive Material 3 design system for multi-venue swimming club scheduling, poolside rollcall, and aquatic progression.
colors:
  primary: "#006874"
  on-primary: "#FFFFFF"
  primary-container: "#9EEFFD"
  on-primary-container: "#001F24"
  secondary: "#B84A14"
  on-secondary: "#FFFFFF"
  secondary-container: "#FFDBCE"
  on-secondary-container: "#380D00"
  tertiary: "#3E5F90"
  surface: "#F6FAFB"
  surface-container-low: "#EFF4F6"
  surface-container: "#E9EFF1"
  surface-container-high: "#E3E9EC"
  surface-card: "#FFFFFF"
  on-surface: "#171D1E"
  on-surface-variant: "#3F484A"
  outline-variant: "#BFC8CA"
  success: "#1B6D3E"
  warning: "#B84A14"
  error: "#BA1A1A"
  dark-surface: "#0E1415"
  dark-surface-container: "#1A2122"
  dark-primary: "#4FD8EB"
  dark-secondary: "#FFB59A"
typography:
  headline:
    fontFamily: "Roboto, PingFang SC, Microsoft YaHei UI, sans-serif"
    fontSize: "22px"
    fontWeight: 700
    lineHeight: 1.28
  title:
    fontFamily: "Roboto, PingFang SC, Microsoft YaHei UI, sans-serif"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: 1.35
  body:
    fontFamily: "Roboto, PingFang SC, Microsoft YaHei UI, sans-serif"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.48
  label:
    fontFamily: "Roboto, PingFang SC, Microsoft YaHei UI, sans-serif"
    fontSize: "12px"
    fontWeight: 600
    lineHeight: 1.3
  metric:
    fontFamily: "Roboto, PingFang SC, Microsoft YaHei UI, sans-serif"
    fontSize: "24px"
    fontWeight: 700
    fontFeature: "tnum"
rounded:
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
  pill: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
components:
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.on-primary}"
    rounded: "{rounded.md}"
    height: "48px"
    padding: "12px 20px"
  card-surface:
    backgroundColor: "{colors.surface-card}"
    textColor: "{colors.on-surface}"
    rounded: "{rounded.lg}"
    padding: "16px"
---

## Overview

QingCheng Swim is an **Operate-mode** native adaptive application governed by Material Design 3. Visual authority comes from calm aquatic tonal hierarchy, crisp tabular figures (`tnum`) for times and lesson balances, drawn vector icons in a single stroke weight, and strict 48×48dp touch targets suited for poolside use. Both daylight and dark appearances are first-class schemes.

## Colors

- **Primary (`#006874` light / `#4FD8EB` dark)**: Deep pool cyan used for primary actions, active navigation indicators, and confirmed swimming metrics.
- **Secondary (`#B84A14` light / `#FFB59A` dark)**: High-contrast lane-marker terracotta orange reserved strictly for actionable alerts (pending deduction confirmations, low-balance warnings, urgent leave approvals)—never decorative backgrounds.
- **Tonal Surfaces**: Elevation is communicated through hue-tinted cool slate-cyan surface containers (`#F6FAFB` -> `#EFF4F6` -> `#FFFFFF` in light; `#0E1415` -> `#1A2122` -> `#252B2D` in dark) with subtle `outlineVariant` hairlines rather than heavy drop shadows or decorative gradient headers.

## Typography

- Uses platform-native Chinese/Latin sans (`Roboto` / `PingFang SC`) mapped strictly to Material 3 roles (`headlineSmall`, `titleMedium`, `bodyMedium`, `labelLarge`, `labelSmall`).
- **Tabular numerals (`FontFeature.tabularFigures()`)** are mandatory on all clock ranges (`16:00–17:00`), stopwatch splits (`41.20s`), distances (`1,500m`), currency (`¥2,600`), and lesson ratios (`7 / 10`).
- Respects system Dynamic Type / Android `font_scale` up to `1.3x` without fixed-height text clipping.

## Layout

- **Compact (< 600dp)**: Top Material `AppBar` + bottom `NavigationBar` (4 destinations) + single `FloatingActionButton.extended` where a screen has one primary creation task.
- **Medium (600–899dp, tablets & landscape phones)**: Compact `NavigationRail` + content pane.
- **Expanded (≥ 900dp, desktop web)**: Extended `NavigationRail` (220dp) + constrained max-width workspace (`1080dp`).
- Spacing follows a strict 4/8/12/16/24dp rhythm, with larger vertical breathing room above section headings (`24dp`) than below (`10dp`).

## Elevation & Depth

- Flat tonal layering (`surface` vs `surfaceContainerLow` vs `Card`) with `1dp` `outlineVariant` borders at 50% alpha; zero decorative gradient blobs or nested cards.

## Shapes

- `12dp` radius on buttons and inputs, `16dp` on content cards, `24dp` on modal bottom sheets with standard Material `showDragHandle: true`.

## Components

- **Navigation**: Native Material 3 `NavigationBar` and `NavigationRail`.
- **Segmented Filters**: Material 3 `SegmentedButton` / tonal `ChoiceChip` rows with 48dp tap targets.
- **Loading**: Tonal skeleton placeholders (`AppSkeletonList`) that respect `MediaQuery.disableAnimations`—never bare mid-screen spinners.
- **Sheets**: Standard Material modal bottom sheets (`showDragHandle: true`, `isScrollControlled: true`, safe-area + IME inset aware).

## Do's and Don'ts

- **Do** use consistent `Icons.*_rounded` vector icons (`16dp`–`20dp`) paired with semantic color roles.
- **Don't** use Unicode emojis (`👦`, `🌊`, `📍`, `🏟️`, `⏱️`, `🎉`) anywhere in headings, labels, avatars, chips, or snackbars.
- **Don't** nest cards inside cards, add decorative background circles, or place one-sided colored border strips on rounded boxes.
- **Don't** use `GestureDetector` without Material ink feedback or touch targets smaller than `48×48dp`.
