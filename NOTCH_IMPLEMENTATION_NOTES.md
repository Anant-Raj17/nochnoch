# Notch Overlay Implementation Notes

This document captures the useful implementation details from the public repo:

- Source repo: `https://github.com/TheBoredTeam/boring.notch`
- Goal: make an app appear to live "behind" the MacBook notch and expand from it

## Core Idea

The app is not actually rendered behind the hardware notch.

The effect is created with a top-level transparent overlay window that:

- sits at the top-center of the display
- has a closed shape that matches the real notch geometry
- uses black fill so the closed state visually disappears into the notch
- expands downward when hovered, dragged onto, or triggered by shortcut

That is the entire illusion.

## What boring.notch Actually Does

### 1. Uses a borderless topmost panel

Their main window is an `NSPanel` configured to behave like an overlay:

- `borderless`
- `nonactivatingPanel`
- clear background
- no shadow
- cannot become key/main
- elevated window level: `.mainMenu + 3`
- joins all spaces and works alongside fullscreen apps

This is the base requirement. Without this, the notch UI will feel like a normal floating window.

## 2. Pins the overlay to the top center of the screen

They position the window like this:

```swift
let origin = NSPoint(
    x: screen.frame.origin.x + (screen.frame.width / 2) - window.frame.width / 2,
    y: screen.frame.origin.y + screen.frame.height - window.frame.height
)
window.setFrameOrigin(origin)
```

This makes the window hug the top edge and center itself over the notch area.

## 3. Measures the real notch size from `NSScreen`

They do not hardcode the closed notch geometry.

They derive it from the display:

- width from `auxiliaryTopLeftArea` and `auxiliaryTopRightArea`
- height from:
  - `safeAreaInsets.top` for real notch height, or
  - `screen.frame.maxY - screen.visibleFrame.maxY` for menu bar height

This is the most important part of making the closed state look native.

### Example logic

```swift
var notchWidth: CGFloat = 185
var notchHeight: CGFloat = 32

if let left = screen.auxiliaryTopLeftArea?.width,
   let right = screen.auxiliaryTopRightArea?.width {
    notchWidth = screen.frame.width - left - right + 4
}

if screen.safeAreaInsets.top > 0 {
    notchHeight = screen.safeAreaInsets.top
} else {
    notchHeight = screen.frame.maxY - screen.visibleFrame.maxY
}
```

## 4. Uses a custom shape, not a rectangle

The closed and open states are rendered with a custom notch-like shape:

- black background
- rounded top and bottom corners
- clipped to a `Shape`
- animated between closed and open sizes

The shape matters. If the closed state is just a plain rounded rectangle, the illusion will look cheap.

## 5. Expands by changing content size, not by swapping windows

They keep one overlay window and animate the content between:

- closed notch size
- open expanded size

Their open size is fixed in the repo:

```swift
let openNotchSize = CGSize(width: 640, height: 190)
```

The closed size is dynamic per screen.

This is the right approach for us too. Do not create/destroy windows for each open/close event.

## 6. Opens on hover with a delay and closes shortly after exit

The notch only reveals itself when interaction happens.

Their hover behavior:

- on hover enter:
  - mark `isHovering = true`
  - if currently closed, wait `minimumHoverDuration`
  - open only if still hovering
- on hover exit:
  - wait a short delay
  - close if no other active interaction is blocking closure

This avoids jitter and accidental flicker.

## 7. Opens on drag entering the notch region

They also detect drag movement globally.

Important detail:

- they define an invisible rectangle at the top-center of the screen matching the open-notch region
- when valid drag content enters that region, they open the UI and switch to their shelf/drop view

This is how file shelf behavior feels spatially attached to the notch.

## 8. Handles multi-display explicitly

They key windows and state by display UUID, not display name.

Why this matters:

- display names are unstable and ambiguous
- UUIDs let them keep one notch overlay per screen when "show on all displays" is enabled

If we support multiple displays, we should do the same.

## 9. Hides or collapses in fullscreen cases

They monitor fullscreen spaces and use that state to suppress the closed notch in some scenarios.

This matters less for the illusion itself, but it matters for polish:

- fullscreen video/apps can look broken if the closed overlay remains visible at the top
- hiding or collapsing the overlay in those cases makes the app feel intentional

## 10. Uses private APIs for some advanced behavior

They use two private/unsafe mechanisms:

- `SkyLight`
- `CGSSpace`

From the code, these appear to support:

- lock-screen visibility behavior
- extra control over spaces/z-order behavior

These are not required for the core notch illusion.

For our implementation, we should treat them as optional and likely avoid them unless we have a very specific need and are willing to accept private API risk.

## What We Should Copy

We should implement these parts first:

1. A single transparent borderless `NSPanel` overlay.
2. Top-center positioning on the target screen.
3. Real closed-notch geometry computed from `NSScreen`.
4. A custom notch-shaped SwiftUI/AppKit view.
5. Smooth size transition from closed notch to open panel.
6. Hover-triggered open with debounce.
7. Delayed close on hover exit.

These seven items are enough to reproduce the main effect.

## What We Should Not Copy Yet

Avoid these in the first pass:

- private `SkyLight` usage
- private `CGSSpace` management
- lock-screen behavior
- screen recording hiding logic
- global drag detection unless our product needs drop-on-notch immediately
- fullscreen heuristics beyond a minimal hide-on-fullscreen rule

These are polish features, not the core mechanism.

## Recommended Implementation Plan For Our Project

## Phase 1: Basic overlay

Build a single overlay panel that:

- is borderless and non-activating
- has clear window background
- sits at `.mainMenu + 2` or `.mainMenu + 3`
- cannot become key/main
- is positioned at screen top-center

Deliverable:

- app shows a black closed notch-shaped view exactly at the hardware notch

## Phase 2: Real geometry

Add a small screen geometry helper:

- `getClosedNotchSize(screen:) -> CGSize`
- detect notch vs non-notch display
- fallback cleanly on non-notch displays

Deliverable:

- closed state matches notch width and height on different displays

## Phase 3: Open/close state machine

Add a simple view model:

- `closed`
- `open`
- maybe later `peeking`

Rules:

- hover enter starts timer
- timer completion opens if still hovering
- hover exit schedules close
- active interactions can suppress close

Deliverable:

- smooth, reliable open/close behavior without flicker

## Phase 4: Expand content downward

Keep the window anchored at the top while the content grows downward.

Important:

- the top edge should feel visually attached to the notch
- expansion should mostly happen below the notch, not above it

Deliverable:

- the app looks like it unfolds from the notch

## Phase 5: Multi-screen support

If needed:

- key display state by display UUID
- create one overlay per active display
- rebuild when screen configuration changes

Deliverable:

- stable behavior on external monitors and display switching

## Minimal API Shape We Should Build

Something this small is enough:

```swift
protocol NotchOverlayControlling {
    func show(on screen: NSScreen)
    func hide()
    func open()
    func close()
    func reposition()
}
```

Suggested supporting pieces:

- `NotchOverlayWindow: NSPanel`
- `NotchGeometryProvider`
- `NotchOverlayViewModel`
- `NotchShape`
- `NotchOverlayRootView`

Keep it small. No extra abstraction beyond this unless the feature grows.

## Practical Build Notes

### Window config

Recommended baseline:

```swift
panel.isFloatingPanel = true
panel.isOpaque = false
panel.backgroundColor = .clear
panel.hasShadow = false
panel.isMovable = false
panel.level = .mainMenu + 3
panel.collectionBehavior = [.fullScreenAuxiliary, .stationary, .canJoinAllSpaces, .ignoresCycle]
```

And:

```swift
override var canBecomeKey: Bool { false }
override var canBecomeMain: Bool { false }
```

### Geometry rules

- Use `safeAreaInsets.top > 0` to detect a notched display.
- Use `auxiliaryTopLeftArea` and `auxiliaryTopRightArea` to compute the real notch width.
- Use `visibleFrame` vs `frame` when you need menu bar height.

### Interaction rules

- Opening on hover should be delayed.
- Closing on hover exit should also be delayed slightly.
- Cancel pending timers/tasks aggressively when hover state changes.
- Do not close while the user is dragging, dropping, or interacting with popovers.

## Risks And Caveats

## 1. Private API risk

Do not base the first version on `SkyLight` or `CGSSpace`.

Reasons:

- App Store risk
- breakage across macOS releases
- unnecessary complexity for the core effect

## 2. Non-notch displays

This effect must degrade cleanly on:

- external displays without a notch
- older MacBooks
- desktops

Best fallback:

- show a centered mini pill in the menu bar region

## 3. Fullscreen edge cases

Fullscreen apps, videos, and space changes can make overlays feel broken.

Plan for:

- screen changes
- resolution changes
- display connect/disconnect
- fullscreen transitions

## 4. Hit-testing edge cases

If the interactive region is larger than the visible shape, the UX will feel wrong.

Make sure:

- hover detection aligns with the visible notch area
- open-state hit testing matches expanded bounds

## Concrete Next Steps For Us

1. Build `NotchOverlayWindow` as a borderless `NSPanel`.
2. Add `NotchGeometryProvider` using `NSScreen` notch APIs.
3. Build a black `NotchShape` closed-state view.
4. Position the overlay at top-center of the selected screen.
5. Add hover debounce to open.
6. Add delayed close on exit.
7. Animate from closed geometry to expanded content.
8. Only after that, decide whether we need drag-to-open, multi-display, or fullscreen suppression.

## Bottom Line

boring.notch works because it is a carefully placed overlay window, not because it bypasses the hardware notch.

The feature we need to build is:

- accurate notch geometry
- top-center overlay placement
- convincing notch-shaped rendering
- disciplined open/close interaction logic

That is enough to make the app feel hidden behind the notch.
