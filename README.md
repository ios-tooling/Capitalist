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

For full merchandising use Apple's native `StoreView` / `SubscriptionStoreView`. The
engine's transaction listener picks up purchases made elsewhere (other devices, Ask to
Buy approvals, renewals) — but see below for purchases started from SwiftUI.

### Purchases made outside Capitalist

A purchase result returned directly to your code — from SwiftUI's purchase action or a
`StoreView` completion handler — does **not** arrive on `Transaction.updates` in that
session, so the listener never sees it. Hand it to `handle` instead; a verified
transaction is finished, recorded and reconciled just as if Capitalist had bought it:

```swift
StoreView(ids: ["com.app.pro", "com.app.coins"])
    .onInAppPurchaseCompletion { _, result in
        try? await capitalist.handle(result)   // Result<Product.PurchaseResult, Error>
    }

let result = try await product.purchase()       // a StoreKit purchase you started
try await capitalist.handle(result)             // → .purchased / .pending / .cancelled
```

Better still, buy through SwiftUI's purchase action with `purchase(_:using:)`
(CapitalistUI). It hosts the confirmation UI in the view's own scene/window on every
platform — no `UIScene` or `NSWindow` to find, and no macOS stall — so it's the
recommended way to buy from SwiftUI:

```swift
@Environment(\.purchase) private var purchase

Button("Go Pro") {
    Task { try await capitalist.purchase("com.app.pro", using: purchase) }
}
```

### Owned as soon as it's bought

StoreKit can hand over a verified transaction a moment before it reports the purchase:
on macOS 27, `Transaction.currentEntitlements` and the subscription status caught up
about 0.2 s after `purchase` returned. So that a product is owned the moment its
purchase is reported, the engine counts a transaction StoreKit has just verified to it
until StoreKit reports the purchase itself, and for a minute at most. After that
StoreKit alone answers again, so a refund or an expiry still takes the product away.

### Offline

`refreshEntitlements()` reconciles from `Transaction.currentEntitlements` without
fetching products, so it's cheap and works offline; call it when you want state
re-checked. `reload()` (and `register`) still reconcile when the product fetch fails,
then throw. If a subscription's status can't be read, its last known status is kept and
access follows `currentEntitlements`; active subscriptions whose products haven't loaded
(a cold, offline launch) still grant access.

### App extensions & widgets

Widgets, intents and other extensions don't need an engine. These static checks read
`Transaction.currentEntitlements` directly:

```swift
let owned = await Capitalist.purchasedProductIDs()
if await Capitalist.hasPurchased("com.app.pro") { … }
if await Capitalist.hasAccess(to: "premium", entitlements: ["com.app.sub": ["premium"]]) { … }
```

They start no listener, finish no transactions, fetch no products, write no cache, and
work offline. `hasAccess` uses the same hybrid mapping as the engine (products you don't
list grant their own id). Subscriptions are trusted as `currentEntitlements` reports them
(active or in grace period) — there's no billing-retry detail; use the engine's
`status(of:)` in the app for that.

### Cached entitlements & App Groups

The engine caches its reconciled entitlements, so a cold launch reflects access before
StoreKit answers. `Capitalist.cachedEntitlements` reads that set synchronously, with no
StoreKit — handy for a widget's first render:

```swift
let unlocked = Capitalist.cachedEntitlements.contains("premium")
```

The cache lives in SharedSettings' UserDefaults store (`.standard` by default). To share
it with an extension, point SharedSettings at your App Group in **both** the app and the
extension, before creating any `Capitalist` (including first touching
`Capitalist.shared`), since `init` reads the cache:

```swift
import SharedSettings

SharedSettings.instance.set(userDefaults: UserDefaults(suiteName: "group.com.app")!)
```

## Testing

`swift test` runs the value-type/logic suites. The StoreKit integration suite uses
`SKTestSession`, which only works in tests hosted by an app, so it runs from the test
harness: `Test Harness/CapitalistTestApp.xcodeproj`'s `CapitalistTestAppTests` target
compiles the package's integration tests by reference and is hosted by the harness app.
It runs hosted on the iOS Simulator. From the package root:

```sh
xcodebuild test -project "Test Harness/CapitalistTestApp.xcodeproj" -scheme CapitalistTestApp \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

Everywhere else the suite skips itself: under `swift test` and
`xcodebuild test -scheme Capitalist-Package`, which don't run inside an `.app`, and when
hosted on macOS, where syncing with the test store reaches the real sandbox and asks for
an Apple ID.

`PurchaseListingTests` (a product is owned the moment its purchase returns) is hosted the
same way and never syncs, so it runs on macOS, the one place StoreKit has been seen to
report a purchase late. It runs only there: on iOS the integration suite makes the same
check, and two suites sharing one test store clear each other's purchases.

```sh
xcodebuild test -project "Test Harness/CapitalistTestApp.xcodeproj" -scheme CapitalistTestApp \
  -destination 'platform=macOS' -only-testing:CapitalistTestAppTests/PurchaseListingTests
```

The first hosted run on a machine or simulator doesn't work: the harness app asks
StoreKit for its products at launch, before the test session exists, and gets none for
as long as it runs. `PurchaseListingTests` then fails saying so, and the integration
suite's sync has asked for an Apple Account instead (cancel it). The session's products
are there from the next launch on, so run it again.

To unit-test your own purchase and paywall logic without StoreKit, back the engine with
an `InMemoryStore` — a fake App Store:

```swift
let store = InMemoryStore(products: ["com.app.pro"], owned: [])
let capitalist = Capitalist(store: store)
try await capitalist.register(productIDs: ["com.app.pro"])

store.purchaseBehavior = .fail(.purchaseFailed("declined"))   // or .succeed / .pending / .cancel
store.failsProductFetch = true                                // simulate offline
store.grant("com.app.pro")                                    // bought elsewhere
store.revoke("com.app.pro")                                   // refunded
await capitalist.refreshEntitlements()
```

An in-memory engine starts empty, runs no transaction listener and never reads or writes
the entitlement cache. `grant`/`revoke` are silent: the engine sees them on its next
`refreshEntitlements()`, `restore()` or `reload()`, so tests stay deterministic.
`productFetchCount` and `syncCount` let you assert what the engine asked for. It models
ownership only — no subscription statuses and no consumable ledger — so test those
against `SKTestSession`. `purchase(_:using:)` takes a SwiftUI `PurchaseAction`, which
can't be constructed in tests; with an in-memory engine it never calls the action.
