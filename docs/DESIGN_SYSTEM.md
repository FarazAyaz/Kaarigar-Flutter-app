# Kaarigar Design System (`kaarigar-app`)

## Visual Direction
- **Material 3** (`useMaterial3: true`), rounded surfaces (`16px`–`20px`), soft diffused shadows, subtle `1px` slate borders, generous whitespace on an **8pt spacing grid**.
- Full **Light Theme** and **Dark Theme** backed by `AppSemanticColors` (`ThemeExtension`).

## Color Tokens (`lib/core/theme/app_colors.dart`)
- **Primary**: Deep Teal / Emerald `#0F766E` (Dark mode luminous teal `#2DD4BF`)
- **Accent**: Warm Amber `#F59E0B` (ratings, highlights, secondary CTAs)
- **Neutrals**: Slate 50–950 (`#F8FAFC` → `#020617`)
- **Semantics**: Success `#059669`, Warning `#D97706`, Error `#DC2626`, Info `#0284C7`

## Typography (`lib/core/theme/app_typography.dart`)
- **Headings**: `Plus Jakarta Sans` (`displayLarge` 32px down to `titleSmall` 13px)
- **Body & Labels**: `Inter` (`bodyLarge` 16px, `bodyMedium` 14px, `bodySmall` 12px, `labelLarge/Medium/Small`)

## Reusable Core Widgets (`lib/core/widgets/`)
| Widget | Purpose |
| --- | --- |
| `AppButton` | `primary`, `secondary` (amber CTA), `outline`, loading spinner, optional leading icon |
| `AppTextField` | Top label, prefix icon, validator, password visibility toggle, error & helper states |
| `AppCard` | 16–20px rounded container with border, soft shadow, optional `onTap` ripple |
| `CategoryChip` | Animated selectable category chip (`Electrician`, `Plumber`, `Carpenter`, `Painter`) |
| `WorkerCard` | Marketplace card with avatar/initials, conditional `VerifiedBadge`, area, skills, `RatingStars`, PKR rate, Book CTA |
| `VerifiedBadge` | Trust pill/compact icon displayed strictly for verified workers |
| `RatingStars` | Warm amber read-only rating display or interactive 1–5 selector |
| `StatusPill` | Semantic status pill for `Pending`, `Accepted`, `Completed`, `Declined` |
| `EmptyState` | Centered zero-data view with tinted icon badge and optional CTA |
| `ErrorState` | Friendly offline/error state with retry CTA |
| `ShimmerLoader` | Theme-aware shimmer skeletons (`ShimmerLoader.box`, `ShimmerLoader.workerCard`) |
| `SectionHeader` | Heading + optional subtitle + optional trailing action |

## Feedback Helpers (`lib/core/utils/feedback_helpers.dart`)
- `showAppBottomSheet` — Rounded 24px top sheet with drag handle, header, and keyboard-safe scroll.
- `showAppSnackBar` — Floating semantic snackbar (`info`, `success`, `warning`, `error`).

## Hidden Design Gallery
- Route: `/__design-gallery` (not shown in app navigation bars; accessible via long-pressing the Kaarigar brand emblem on the bootstrap screen, the dev button on the Phase 2 screen, or `--dart-define=INITIAL_ROUTE=/__design-gallery`).
- Includes an instant **Light / Dark** toggle in the AppBar.
