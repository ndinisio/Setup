# Changelog

All meaningful changes to **setup**, grouped by version.

Commits follow the project convention `vX.Y - "Details of this commit"`.

---

## v0.7 — Human Interface Guidelines audit

A deliberate pass over the finished interface, checking navigation, typography,
iconography, colour, materials, accessibility, Dynamic Type, dark mode, motion,
empty states, errors, destructive actions and touch targets.

**Confirmed clean**

- No hard-coded font sizes anywhere; every text style is semantic.
- No explicit Liquid Glass, blur or material on the content layer. Navigation
  bars, the tab bar, toolbars and sheets take the system material on their own,
  which is what Apple's iOS 26 guidance asks for.
- No `withAnimation` anywhere, so there is no custom motion to gate behind
  Reduce Motion — native transitions already respect it.
- Every screen has a navigation title except the two that correctly should not:
  the inventory grid, which is embedded content, and onboarding, which carries
  its title in the content.
- Every icon-only toolbar button carries a readable title, so it renders as a
  symbol and reads as words.
- Status is always said twice — a symbol and a word — before colour is applied.
  The two remaining colour uses sit on symbols beside text that carries the
  meaning on its own.
- Empty states use `ContentUnavailableView` in all six places one is reachable.

**Fixed**

- Thumbnails in the detail and editor screens used fixed 76pt and 60pt frames
  that would not grow with the text size. Both are now `@ScaledMetric`.
- The price field was capped at 120pt, which would clip at accessibility text
  sizes. It now sizes itself.
- The detail screen printed the item's name in the content header while the
  navigation bar was already showing it forty points above. The header now
  leads with brand and model; the navigation bar carries the name and keeps it
  visible while scrolling. The category line is suppressed when it would repeat
  the subtitle.
- Removed a redundant `.tint(.accentColor)` that restated the asset catalogue.

---

## v0.6 — Documentation and UI tests

**Added**

- `README.md` documenting the app, requirements, build and AI setup, the
  architecture and the reasoning behind its main decisions, how the offline
  intelligence works, the AI fallback rules, what is and isn't sent to a
  provider, testing, and the deliberate omissions.
- `CHANGELOG.md` (this file).
- `SetupUITests` covering launch, adding an item, cancelling an add, browsing to
  an assessment, search, Settings, and a test asserting the app is fully usable
  with no API key configured.
- `LaunchEnvironment` — `-uiTesting` runs the app against an in-memory store and
  skips onboarding so UI runs are deterministic and leave nothing behind;
  `-seedSampleSetup` loads the example inventory.

**Notes**

- UI tests match rows by label containment rather than exact match, because rows
  combine their accessibility children into one element. That is correct for
  VoiceOver — a row should be read as one thing — and the tests are written to
  match how the app really exposes itself.

---

## v0.5 — Unit tests

**Added**

- Around 90 tests across nine suites, using Swift Testing.

**Covered**

- **Lifecycle** — banding is checked for degeneracy (a laptop of varying age
  alone must reach all five statuses); age is judged against the category rather
  than a fixed number of years; poor condition outranks a young age; an unknown
  purchase date produces no forecast; no headline may contain "will fail", "must
  replace" or "expires".
- **Fallback chain** — a transient failure earns exactly one retry; a rejected
  key skips the retry; a refusal and an oversized context do not fall back at
  all; when both providers fail the most informative error survives.
- **Validation** — JSON recovered from fences, prose, braces inside strings and
  escaped quotes; empty answers rejected; advice with no conditions rejected;
  unknown verdicts fall back to *wait*; ids the model was never shown are
  dropped, tested end to end through the service.
- **Privacy** — a serial number cannot reach the context; prices and locations
  are withheld unless the question calls for them; withheld items are counted
  and the overview still states real totals.
- **Data** — export round trips every field including serial numbers; importing
  twice adds nothing the second time and never overwrites; deletion removes every
  reference; links are symmetric; the example setup is removable without touching
  anything real.

---

## v0.4 — App Intents

**Added**

- `GearEntity` with an `EntityStringQuery` that reuses the app's own search, so
  Siri and the search field find the same things.
- Five intents: add equipment, show an item, show a category, show what needs
  attention, and a spoken setup summary that answers without launching the app.
- `CategoryGroup` conforms to `AppEnum`, so a shortcut can name a whole shelf of
  the setup rather than only one item.
- `SetupShortcuts` with spoken phrases for each.

**Notes**

- Asking the AI advisor is deliberately *not* an intent: it is a network round
  trip that can take seconds and may need a key, which makes a poor Siri answer.
- `PersistenceStore.shared` and `Navigator.shared` are the app's only shared
  instances. Both exist because App Intents run without a view hierarchy, so
  there is nowhere to inject from. Views still use the environment.

---

## v0.3 — App shell, navigation and every primary screen

**Added**

- **Navigation** — four top-level destinations in a native tab bar (Home, My
  Setup, Discover, Search, the last carrying the search role). Each tab owns its
  own stack and path. Adding equipment is a toolbar action, never a tab.
- **Home** — an adaptive overview built from what the setup actually contains.
  Every section can disappear; the best state of the screen is a short one saying
  nothing needs doing.
- **My Setup** — list and grid layouts, sorting, grouping, filtering, favourites,
  swipe actions and context menus, all behind one toolbar menu. Groups follow the
  inventory rather than a fixed taxonomy.
- **Detail** — status and reasoning first, purchase records and serial number
  behind a disclosure, the serial hidden until asked for. Relationships,
  connectors, and a cached AI insight that the rest of the screen doesn't depend
  on.
- **Add / edit** — one form for both, requiring only a name, with an optional AI
  lookup offered inline. Edits work on a draft so Cancel actually cancels under
  SwiftData autosave.
- **Discover** — purchase advisor and free-form questions, plus locally-derived
  findings that work with no AI at all.
- **Search** — matches names, brands, models, categories, locations, notes and
  connector names; browses the setup by category before anything is typed.
- **Settings** — a conventional `Form` hierarchy: AI keys and models, appearance,
  notifications, data (export / import / example / delete all), privacy, about,
  and a developer screen.
- **Onboarding** — one screen, three points, and a way out of it. No account, no
  permissions, no questionnaire.
- **Notifications** — warranty and reassessment reminders, both off by default,
  with permission requested at the moment a switch is turned on.
- **Export / import** — plain versioned JSON; import merges by id and never
  overwrites, so importing the same file twice doesn't duplicate anything.

**Changed**

- Replaced the Xcode template's `Item` model and `ContentView`.
- The model container now falls back to memory rather than terminating if the
  store can't be opened, and Settings says so plainly.

**Notes**

- Departs from the brief's three-button scan/search/manual chooser when adding.
  Both branches led to the same form, so the step added a tap without adding a
  decision.
- Camera scanning is not implemented: it needs an Info.plist camera usage
  description, which is a build setting Xcode owns. See the README.

---

## v0.2 — Domain model, offline intelligence and the AI provider layer

**Added**

- **`Gear`** — one SwiftData record for devices and accessories alike. Enums
  persist as raw strings so an unknown value from a future build decodes as
  `.other` rather than failing to open the store.
- **`GearSnapshot`** — an immutable `Sendable` value copy that every engine works
  on. It has no `serialNumber` field, which makes the app's strongest privacy
  guarantee structural rather than a filter.
- **`LifecycleEngine`** — weighs age as a fraction of a category service life
  alongside condition, battery dependence, connector maturity and warranty
  cover, and returns its reasons.
- **`CompatibilityEngine`** — what plugs into what, what connects to nothing, and
  what has no recorded power source.
- **`SetupHealthEngine`** — five named dimensions with a reason each. No score.
- **`AIProvider`** — the only seam that knows an HTTP endpoint exists, with
  `ClaudeProvider` primary and `GroqProvider` as a real fallback behind it.
- **`AIService`** — orchestration with typed errors and a narrow fallback rule.
- **`AIContextBuilder`** — relevance ranking, a hard item cap, and
  sensitivity rules for prices and locations.
- **`AIResponseValidator`** — the only route from a model into the interface;
  drops any item id the model was not shown.
- **`KeychainCredentialStore`** — keys on device only, never in source, with a
  `DEBUG`-only environment-variable path for development.

---

## v0.1 — Repository hygiene

**Added**

- `.gitignore` covering Xcode user state, build products and DerivedData.

**Removed**

- Tracked `xcuserdata` files. They record which scheme was last selected and
  where the editor windows were — per-developer state that produces a diff for
  everyone who opens the project.
