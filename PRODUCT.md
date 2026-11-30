# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users

- **Parents & Adult Swimmers**: Parents managing one or multiple children (e.g., two siblings at different swimming stages) who book 1-on-1 private lessons, submit leave requests, confirm post-lesson attendance deductions, and review four-stroke skill progress and stopwatch times.
- **Swimming Coaches**: Poolside instructors working across multiple club venues who publish 1-on-1 availability slots, book on behalf of parents, run fast post-session rollcalls (batch distance + individual stopwatch splits and skill node updates), submit offline-payment package requests, and track monthly lesson-fee earnings.
- **Club Managers (Directors)**: Multi-venue swimming club owners/managers (often also coaching classes themselves) who oversee revenue, unconsumed lesson liabilities, coach package-enrollment approvals, attendance dispute resolutions, fixed small-group/long-term squad scheduling, coach fee rates, and custom skill-tree standards.

## Product Purpose

QingCheng Swim (青橙私教) runs daily lesson scheduling, transparent attendance deduction, and structured aquatic skill progression for multi-venue swimming clubs—replacing error-prone WeChat chat tallies with an auditable loop across parents, coaches, and club managers.

## Positioning

A multi-venue swimming club operating system built around swimming-specific progression (six-stage four-stroke skill tree + split stopwatch curves) and a dispute-free lesson ledger (offline payment with manager approval + 24-hour auto-confirmed rollcall deductions + parent phone auto-claiming).

## Operating Context

- Coaches operate phones one-handed in humid, bright poolside environments immediately between classes.
- Parents check schedules, leave rules, and lesson confirmations in brief mobile sessions, often switching between two children under one phone number.
- Club managers review approvals and payroll both on mobile phones on the go and on wide desktop/tablet screens at the front desk.

## Capabilities and Constraints

- Single club brand with multiple pool venues (`Venue`).
- Three class types: `ONE_ON_ONE` (coach-bound self-booking or proxy booking), `SMALL_GROUP` (1-on-N fixed class roster), and `LONG_TERM` (squad training fixed class roster), all billed by lesson count per package.
- Offline payment collection with online package recording: manager entries take effect immediately; coach entries require one-tap manager approval.
- Configurable free-cancellation window (default 6h before start), 24-hour parent confirmation window with scheduled auto-confirm, and low-balance renewal alerts (default ≤ 3 lessons).
- Structured text + numeric training logs only (no video/photo upload or object storage dependency).

## Brand Commitments

- Brand name: **青橙私教** (QingCheng Swim).
- Palette anchor: Aquatic deep cyan/teal paired with lane-buoy warm orange (`青` + `橙`).

## Product Principles

1. **Poolside speed first**: Coaches complete multi-student rollcall, distance logging, and split timing in seconds without fighting small targets or mandatory typing.
2. **Zero-dispute ledger**: Every package opening, manual adjustment, deduction confirmation, and reversal leaves an explicit timestamped audit trail visible to both sides.
3. **Adaptive native ergonomics**: Compact phones use Material 3 bottom navigation and bottom sheets; medium tablets/landscape use a navigation rail; desktop browsers use an expanded rail without shipping stretched phone screens.
4. **Data over decoration**: Swimming times, distances, and remaining lesson counts lead with crisp tabular numerals and semantic state tokens rather than decorative chrome.
