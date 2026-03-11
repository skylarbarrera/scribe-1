# Whisker Native Polish — Phase 3 Coding Brief

## Context
Whisker is a macOS menubar popover app (320×480pt). Swift/SwiftUI on the `dev` branch.
Phase 1 shipped: system colors, HoverHighlight, skeleton components, PressableButton, PulseModifier.
Phase 2 shipped: tab animation, content transitions, scroll fading, cursor, dividers, typography, empty states, header.

Now ship Phase 3 — the remaining native-feel gaps vs Readout.app quality.

## Repo
`~/Projects/whisker` — branch `dev`

## Tasks (in priority order)

### 1. Wire Up Skeleton Loading States
The skeleton views (`MeetingsTabSkeleton`, `VoicesTabSkeleton`, `AccountTabSkeleton`) exist but are NEVER used. Views jump straight to content with no loading state.

Wire them in:
- In `MeetingsTab`: show `MeetingsTabSkeleton` while `state.meetings` hasn't been fetched yet. Add an `isLoaded` or equivalent state to `AppState` so we know when the first fetch completes. Transition from skeleton → content with `.transition(.opacity)` and `withAnimation(.easeOut(duration: 0.25))`.
- In `VoicesTab`: show `VoicesTabSkeleton` while speakers haven't loaded yet. Same pattern.
- In `AccountTab`: show `AccountTabSkeleton` while profile data hasn't loaded. Same pattern.

The key insight from Readout: **no view ever shows blank → spinner → content. It's always skeleton → content.**

If `AppState` already loads data immediately (synchronous), add a brief artificial delay (~0.3s) on first appear so the skeleton is visible, OR gate on a `hasFetched` bool that flips after the first `.task` completes.

### 2. Respect `prefers-reduced-motion`
No accessibility motion handling exists anywhere in the codebase.

- Add `@Environment(\.accessibilityReduceMotion) var reduceMotion` where needed.
- In `PopoverView`: skip tab content transition when `reduceMotion` is true (just swap instantly).
- In `PulseModifier`: use static opacity (0.7) instead of pulsing animation.
- In `SkeletonPhaseProvider`: use static opacity instead of shimmer.
- In `HoverHighlight`: keep the color change but skip the animation.
- In `AnimatedNumber`: show final value immediately, no count-up.
- In `PressableButton`: skip the scale animation.

### 3. AccountTab: Use FadingScrollView
`MeetingsTab` and `VoicesTab` use `FadingScrollView`, but `AccountTab` uses a plain `ScrollView`. Replace it with `FadingScrollView` for consistency.

### 4. Staggered List Entrance Animation
When tab content appears, list items should fade in with a subtle stagger — not all at once. This is the Readout "SectionEntrance" equivalent.

Create a reusable modifier:
```swift
struct StaggeredEntrance: ViewModifier {
    let index: Int
    let total: Int
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(appeared || reduceMotion ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 8)
            .onAppear {
                guard !reduceMotion else { appeared = true; return }
                withAnimation(.easeOut(duration: 0.3).delay(Double(min(index, 8)) * 0.04)) {
                    appeared = true
                }
            }
    }
}
```

Apply to `MeetingRow` items in `MeetingsTab` and `SpeakerRow` items in `VoicesTab`. Cap the stagger at 8 items (items beyond that appear with the 8th).

### 5. StatusBadge Online Pulse
The green "Online" dot in `StatusBadge` is completely static. Add a subtle breathing pulse when online — a gentle opacity oscillation (0.6 → 1.0) on a 2s cycle. Respect `reduceMotion`. When offline, the red dot stays static (no pulse).

## Build Verification
After all changes: `xcodebuild -scheme Scribe -configuration Debug build` must pass.

## Commit
Single commit with message: `polish: phase 3 — skeleton loading, reduced motion, staggered entrance, status pulse`
Push to `dev`.

When completely finished, run this command to notify me:
openclaw system event --text "Done: Whisker Phase 3 — skeleton loading wired, reduced motion support, staggered list entrance, status pulse, AccountTab fading scroll" --mode now
