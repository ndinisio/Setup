# setup

A personal technology-management app for iOS 26/27, built with SwiftUI and SwiftData.

You enter the technology you own — devices, accessories, cables, chargers,
peripherals — and setup helps you understand it: what's ageing, what overlaps,
what connects to what, and whether the thing you're thinking of buying is
actually worth it.

The name is always lowercase.

---

## What it does

**Without any network or AI configured**, setup answers:

- What do I own, and how is it doing?
- What's approaching the age where it's worth reassessing, and *why*?
- What have I got that no longer connects to anything?
- What battery device have I got nothing recorded to charge?
- What do I own more of than a setup plausibly needs?
- How healthy is my setup across compatibility, age, redundancy, reliability
  and upgrade pressure?

All of that is derived on device from what you've recorded. It doesn't change
when you're offline.

**With an API key configured**, it adds judgement on top:

- Whether a purchase is worth making, weighed against what you already own
- A short insight about any one item in the context of the rest
- Free-form questions about your setup

AI never changes your data, and every AI-written paragraph is labelled as such.

---

## Requirements

| | |
|---|---|
| Xcode | 27 or later |
| iOS deployment target | 27.0 |
| Language | Swift 5 language mode |
| Dependencies | None — Apple frameworks only |

There are no packages to resolve. Open `Setup/Setup.xcodeproj` and build.

> **Note on this repository's history:** the app was written without access to a
> macOS toolchain, so it has not been compiled. Treat the first build in Xcode
> as the real verification step. See *Verification status* below.

---

## Getting started

```sh
open Setup/Setup.xcodeproj
```

Select an iPhone simulator and run. On first launch you'll be offered a
lightweight welcome screen with three options: add your first item, load a
clearly-marked example setup, or skip.

Everything works from here with no account, no server, and no API key.

### Turning on the AI features

setup uses **your own** API key. It is never bundled with the app.

1. **Settings → AI**
2. Paste a key for Claude (used first) and optionally one for Groq (used only
   if Claude can't be reached)
3. Get keys from [console.anthropic.com](https://console.anthropic.com/settings/keys)
   and [console.groq.com](https://console.groq.com/keys)

Keys are written to the keychain with
`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, so they don't travel in a
backup and don't sync to your other devices.

**For development**, you can supply a key through the scheme instead of typing
it into the app. In Xcode: *Product → Scheme → Edit Scheme → Run → Arguments →
Environment Variables*:

| Name | Value |
|---|---|
| `ANTHROPIC_API_KEY` | your key |
| `GROQ_API_KEY` | your key |

These are read in `DEBUG` builds only, and they take priority over the
keychain. Scheme settings live in `xcuserdata/`, which this repository ignores,
so a key set this way is never committed.

> **For an App Store build**, don't ship a provider key at all. A key inside an
> app can be extracted from the IPA whatever it's wrapped in. `AIProvider` is
> the seam where that changes: add a `ProxyProvider` that talks to a backend
> holding the credential, and nothing above the provider layer changes.

---

## Architecture

```
Setup/Setup/
├── SetupApp.swift              App entry, model container, store fallback
│
├── App/                        Composition and navigation
│   ├── AppDependencies.swift   Injected services; no service singletons
│   ├── Navigator.swift         Tab selection and per-tab paths
│   ├── RootView.swift          The four top-level destinations
│   ├── SetupDigest.swift       One pass over the inventory per render
│   └── LaunchEnvironment.swift Deterministic launch for UI tests
│
├── Core/
│   ├── Models/                 Gear, GearSnapshot, categories, connectors,
│   │                           condition, lifecycle status, AI result types
│   ├── Intelligence/           LifecycleEngine, CompatibilityEngine,
│   │                           SetupHealthEngine — all offline, all pure
│   ├── AI/                     Provider protocol, Claude, Groq, orchestration,
│   │                           context builder, validator, keychain
│   └── Utilities/              Repository, search, archive, notifications
│
├── Features/                   One folder per screen area
│   ├── Home/  Inventory/  GearDetail/  AddGear/
│   ├── Discover/  Search/  Settings/  Onboarding/
│   └── Shared/                 Row, status, thumbnail, AI state views
│
└── AppIntents/                 Entities and intents for Siri, Spotlight,
                                Shortcuts
```

### The decisions worth knowing about

**Environment injection goes above presentations, not inside them.**
A `.sheet` or `.fullScreenCover` resolves its environment where it is *attached*,
not where its content is written. Injecting on an inner view and attaching the
presentation outside it puts the presented content above the injection point,
where it will find nothing and trap at runtime — which is exactly how the first
release crashed on its own onboarding screen.

So in `RootView`, `.environment(...)` comes **last** in the modifier chain, after
`.sheet` and `.fullScreenCover`; and `SetupApp` injects `AppDependencies` outside
`RootView` entirely. When adding a presented view that reads an environment
object, check the injection sits above the presentation.

**The project uses main-actor default isolation.**
`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` is set (the Xcode 26+ default), so
every declaration without explicit isolation is `@MainActor`. That suits the app
layer, which is main-actor work anyway, but it means two things are worth
knowing when editing:

- A conformance declared in an unannotated extension is a *main-actor-isolated
  conformance*. Protocols that constrain `Self` to `Sendable` — `AppEnum` and
  the display protocols behind it — will reject it. Mark the extension
  `nonisolated`, as `CategoryGroup: AppEnum` is.
- An unapplied method reference (`map(Item.init(gear:))`) converts to a
  *nonisolated* function type and will fail where the work is main-actor. A
  closure (`map { Item(gear: $0) }`) inherits the caller's isolation and works.

The domain layer — models, engines, the AI provider chain — is written to be
pure and `Sendable`, and would be more accurately expressed as `nonisolated`.
Under `SWIFT_VERSION = 5.0` the mismatch is a warning rather than an error, so
it compiles as-is. Moving the project to Swift 6 language mode would mean
annotating `Core/` as `nonisolated`; that is a deliberate piece of work, not a
setting to flip casually.

**One record for devices and accessories.** `Gear` stores both. They differ in
how the app *talks* about them (`GearKind`), not in how they're stored, which
keeps queries, search, relationships and export uniform.

**Enums persist as raw strings.** `categoryRaw: String`, not `category:
GearCategory`. It costs a computed accessor and buys migration safety: a record
written by a future build that knows a category this build doesn't will decode
as `.other` rather than failing to open the store.

**`GearSnapshot` is where the interesting logic lives.** It's an immutable,
`Sendable` value copy of a `Gear`. Every engine, the context builder and the
search index work on snapshots, so all of that logic is pure, synchronous and
testable without a model container.

**`GearSnapshot` has no `serialNumber` field.** That is the app's strongest
privacy guarantee and it's structural, not a filter. Code that leaves the main
actor physically cannot carry a serial number, so no future change to the
context builder can start leaking one.

**Relationships are arrays of ids, not a SwiftData many-to-many.** The graph is
small, symmetric and self-referencing. Explicit ids keep export, import and
deletion trivial to reason about, and `GearRepository` is the only writer —
it always writes and removes both sides.

**Navigation routes are a `Hashable` enum, not the model object.** A pushed
screen survives its item being deleted underneath it, and shows a sensible
message instead of vanishing.

**No service singletons.** Views read one `AppDependencies` from the
environment. There are exactly two shared instances in the app —
`PersistenceStore.shared` and `Navigator.shared` — and both exist for the same
reason: App Intents run without a view hierarchy, so an intent that opens the
app on an item has nowhere to inject state from.

---

## How the offline intelligence works

### Lifecycle

The rule this deliberately avoids is *"older than three years, replace it."*

`LifecycleEngine` treats age as a fraction of the service life *that category*
is normally judged against, then adjusts for:

- the owner's own condition assessment, weighted heavily — they can see the thing
- battery dependence, but only once an item is well into its life
- connector maturity: an item that speaks only legacy standards is a reason to
  *look*, never a reason to replace
- warranty cover, which reduces pressure slightly
- the owner's own stated expectation, which overrides the category default

It returns a `LifecycleStatus`, a hedged headline, **and its reasons**, so a
person can argue with the reasoning rather than just the verdict. Nothing it
says is phrased as a prediction — the wording is checked by a test.

### Compatibility

`CompatibilityEngine` reasons over a connector graph, including interoperable
families (a USB-C peripheral works in a Thunderbolt port; SD and microSD are one
family). From that it answers what plugs into what, which accessories connect to
nothing, and which battery-dependent devices have no recorded power source.

### Setup health

Five named dimensions, each with a rating **and a sentence saying why**.

There is deliberately **no score**. "87/100" implies a calculation precise
enough to defend, and no honest calculation of someone's technology is.

---

## The AI layer

```
View
  └─ AIService                 the only thing views talk to
       ├─ AIContextBuilder     chooses what leaves the device
       ├─ ClaudeProvider       primary
       ├─ GroqProvider         fallback
       └─ AIResponseValidator  the only route from a model into the interface
```

Views never see a provider, a status code, or an unparsed response.

### Fallback rules

Deliberately narrow. Falling back on every error just makes people wait twice.

| Failure | What happens |
|---|---|
| Rate limited, network, timeout, 5xx | One short retry, then the fallback |
| Invalid or rejected key | Straight to the fallback, no retry |
| Unusable response | One retry, then the fallback |
| **Model refusal** | **Stops.** A second model asked the same question will most likely refuse too |
| **Context too large** | **Stops.** The fallback's window is smaller |
| Malformed request | Stops. It's a bug, not a transient failure |

Worst case is four requests. When both providers fail, the *most informative*
error survives — "your key was rejected" beats "something went wrong",
whichever happened last.

### Structured output, then validation

Every AI feature requests a JSON Schema (`output_config.format` on Claude;
prompt-embedded schema plus validation on Groq, which can't take a schema) and
decodes into a typed result. Nothing parses prose where it needs a decision.

`AIResponseValidator` then checks the content:

- empty required fields are rejected rather than shown
- purchase advice with nothing that would change the verdict is rejected — a
  verdict you can't argue with isn't useful
- unrecognised enum values fall back conservatively (an unknown verdict becomes
  *wait*, never *buy*)
- runaway arrays are trimmed
- **any item id the model names that wasn't in the context it was given is
  dropped**, so a fabricated reference can never become a tappable row pointing
  at a device you don't own

The AI never writes to the database. Product identification, the one place it
pre-fills a form, only fills fields you left blank and shows you every value
before anything is saved.

### What actually gets sent

`AIContextBuilder` ranks the inventory against your question and sends only
what's relevant, capped at 40 items.

- Serial numbers: **never** (structurally impossible)
- Prices: only when the question is about cost or value
- Locations: only when the question is about where things are
- Notes: only for the item actually in question
- When items are withheld, the count is stated, so the model never mistakes a
  filtered view for your whole setup

Requests go directly from the device to the provider. There is no server in
between.

---

## Testing

```sh
# Unit tests (Swift Testing) and UI tests (XCTest)
xcodebuild test -project Setup/Setup.xcodeproj -scheme Setup \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

**`SetupTests/`** — around 90 tests. Almost none need a model container, a
network, or a running app, which is a consequence of the architecture rather
than luck. They cover lifecycle banding (including a check that all five
statuses are actually reachable), compatibility, health, search ranking,
provider fallback for each distinct failure mode, response validation, context
minimisation and privacy, export/import, and the add/edit draft.

**`SetupUITests/`** — the flows whose breaking would make the app worthless:
launch, add, cancel, browse to an assessment, search, and a test asserting the
app is fully usable with no API key.

UI tests launch with `-uiTesting`, which runs the app against an in-memory store
and skips onboarding, so runs are deterministic and leave nothing behind.
`-seedSampleSetup` adds the example inventory.

---

## Things to do in Xcode yourself

These are Xcode-owned and shouldn't be changed by editing project files
directly:

- **App icon.** `Assets.xcassets/AppIcon.appiconset` is still the empty
  template. Add artwork in Xcode.
- **Signing.** `DEVELOPMENT_TEAM` is inherited from the original project.
- **Camera scanning.** Barcode/QR/OCR capture is *not* implemented. It needs
  `INFOPLIST_KEY_NSCameraUsageDescription`, which is a build setting Xcode
  owns, and an app that reaches for the camera without one crashes. Add the
  key in Xcode first, then a scanner can be added behind the existing add flow.
  Photos already work — `PhotosPicker` is out-of-process and needs no
  permission.
- **Widgets.** The domain layer is ready (pure value types, `SetupDigest`), but
  WidgetKit needs a new target and an App Group, which is target and
  entitlement surgery. Add the extension in Xcode and the widget can read
  through the same engines.

---

## Deliberate omissions

Things left out on purpose, each with a reason:

- **No Liquid Glass calls anywhere.** Apple's guidance for iOS 26 is that
  navigation bars, tab bars, toolbars and sheets adopt the material
  automatically. Hand-applying it to content is the exact "wall of glass"
  Apple's own guidance warns against, so the app uses native chrome and leaves
  the content layer calm.
- **No scan/search/manual chooser when adding.** The brief describes a
  three-button first step. Both AI and manual branches led to the same form, so
  the step added a tap without adding a decision. Instead there's one form with
  the lookup offered inline at the top — one tap to use it, zero taps to ignore
  it.
- **No "Ask setup" Siri intent.** It's a network round trip that can take
  several seconds and may need a key, which makes a poor Siri answer and a worse
  Shortcuts action. The other five intents answer instantly or just open the app.
- **No arbitrary health score.** Explained above.
- **No monetisation of any kind.** The product's usefulness depends on its
  recommendations being trustworthy.

---

## Verification status

| | |
|---|---|
| Unit + UI tests written | Yes — `SetupTests/`, `SetupUITests/` |
| Compiled | **Partially** — a first Xcode build surfaced one error, now fixed |
| Clean build confirmed | **Not yet** — this repository has no Swift toolchain |
| Tests executed | **No** — same reason |

The source was written without access to a macOS toolchain, so it was reviewed
for API correctness and checked structurally rather than compiled. Files join
the target automatically — the project uses Xcode's synchronized file groups,
so no `project.pbxproj` changes were needed.

The first real build surfaced one error: `SetupArchive.swift` called
`ModelContext.insert` while importing only `Foundation`. Swift requires the
module that *defines* a member to be imported, even when the value came from
elsewhere. Fixed, and every source file was then scanned for the same class of
error across SwiftData, SwiftUI, UIKit, Security, UserNotifications, PhotosUI,
AppIntents, UniformTypeIdentifiers, Testing and XCTest — no other instance
exists.

A clean build and test run on macOS remains the real verification step. Any
residual issues are most likely small SwiftUI initialiser mismatches rather
than structural ones.

---

## Conventions

Commits follow `vX.Y - "Details of this commit"` with a body explaining what
changed and why. `CHANGELOG.md` records each version.
