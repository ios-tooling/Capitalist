# Capitalist

A small, modern StoreKit 2 wrapper for Apple platforms. On-device only (no server,
no receipt validation), `@Observable`, Swift 6, SwiftUI-first.

- **Platforms:** iOS 18 · macOS 15 · watchOS 11 · tvOS 18 · visionOS 2
- **Products:** `Capitalist` (engine) and `CapitalistUI` (thin SwiftUI helpers)

## Concepts

- **`ProductID`** — a string-backed identifier. Use it from a compile-time `enum`
  (via `CapitalistProductDescribing`) or build one at runtime from server data.
- **`Entitlement`** — a named capability a product unlocks. A product may declare the
  entitlements it grants; if it declares none, it grants an entitlement equal to its own
  id, so feature-gating works product-centrically with zero configuration (the *hybrid*
  model).
- **`Capitalist`** — a `@MainActor @Observable` engine. It runs a single long-lived
  `Transaction.updates` listener and reconciles ownership/subscription state from
  `Transaction.currentEntitlements`.

## Usage

```swift
import Capitalist

// Type-safe products
enum Shop: String, CapitalistProductDescribing {
    case pro = "com.app.pro"
    case coins = "com.app.coins"
    var entitlements: [Entitlement] { self == .pro ? ["premium"] : [] }
}

let capitalist = Capitalist.shared
try await capitalist.register([Shop.pro, Shop.coins])

// Or runtime / server-driven ids:
try await capitalist.register(productIDs: ["com.app.tier_\(tier)"],
                              entitlements: ["com.app.tier_\(tier)": ["premium"]])

try await capitalist.purchase("com.app.pro")
if capitalist.hasAccess(to: "premium") { /* unlock */ }
switch capitalist.status(of: "com.app.sub") { case .inGracePeriod: …; default: … }
```

### SwiftUI

```swift
import CapitalistUI

ContentView()
    .environment(Capitalist.shared)          // inject

// in a view:
@Environment(Capitalist.self) var capitalist
PurchaseButton("com.app.pro") { Text("Go Pro") }
.onEntitlementChange("premium") { unlocked in … }
```

For full merchandising use Apple's native `StoreView` / `SubscriptionStoreView`; the
engine's transaction listener keeps Capitalist's state in sync regardless of how a
purchase is initiated.

## Testing

`swift test` runs the value-type/logic suites. The StoreKit integration suite uses
`SKTestSession` and runs under Xcode / `xcodebuild test` (it auto-skips under the SwiftPM
CLI test helper, where `SKTestSession` has no backing store).
