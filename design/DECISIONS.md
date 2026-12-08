# Design decisions

One line per decision, written when it is made:
`date | choice | reason | alternatives rejected`.

This file is fork-only (see `FORK.md`) and starts on 2026-12-07. Earlier
rulings are not copied here: they are pinned by
`macos/Tests/TraceCommonsAppTests/DesignRulings*Tests.swift` and by the dated
comments beside the code they govern. Where the rest lives is in
`design/CONVENTIONS.md`.

## 2026-12-07, merging upstream `main` (9dd746c99) into the fork

- 2026-12-07 | Home's promo (campaign) card has an X; a closed card comes back when the feed's campaign changes | Ron, on this merge: take upstream, where the product owner kept the X on 2026-11-09 (#2040) | No X on the promo card (Ron, 2026-11-05 and 2026-11-09; the fork's state until this merge)
- 2026-12-07 | A tab lifts after a 0.35s held press and only then follows the pointer | Ron, on this merge: his 2026-11-02 ruling stands in the fork | Upstream's lift on hover and plain drag (#1995, kept in #2040)
- 2026-12-07 | The edge rail has three peeks: Private AI, Traces, Insights (subscription usage) | Ron, on this merge: take upstream's #2371; it fits the 2026-10-11 rule that each peek is a compact summary of an app tab | Private AI and Traces only (Ron, 2026-10-22), with the Insights peek hidden in the fork
- 2026-12-07 | The flow map's dashes run on upstream's own 30 fps timeline, with the fork's wrapped dash phase | Not a ruling, a merge resolution: it keeps upstream's CPU cut (#2268) and the fork's fix for dashes that stopped moving (fork PR #2); nothing changes on screen | Either side alone
- 2026-12-07 | NEAR AI hub concept is a clickable canvas prototype (https://claude.ai/artifact/DVhFZMEUMWeHBPXbXXp85i, sources in design/refs/near-ai-hub-concept/), not a native build | Ron asked to build out the concept; the model is still being settled with the team, and a canvas is cheap to change. Claude's reading, not a ruling | Native SwiftUI screens first
- 2026-12-07 | Default install is the hub, Chat, the menu bar item and edge rail, and Settings, as one background app | Ron's brief, matching the team summary of 2026-12-01 (chat is the hub, installed by default) | Gateway as the default app with chat inside it
- 2026-12-07 | Gateway (Private AI tools and traces) stays a separate app with its own chat and search; first run offers it with the switch off, and it stays installable from the hub, the menu bar panel and Settings | Ron's brief; nothing pre-selected in first run (NDS-32) | Bundling Gateway in the default install; pre-selecting it
- 2026-12-07 | Concept first run is Welcome, Apps, Gateway, Join, Ready on one stage; sign-in last; the Gateway step's primary reads Skip until the switch is on, then Continue | Carries the 2026-11-05 Skip/Continue ruling and NDS-32 into the new flow. Draft, not confirmed by Ron | Keeping the shipped Tools, Private AI, Traces, Uses, Join steps in the default install
- 2026-12-07 | Hub lists partner apps as cards with glass Install, Open or Send link buttons; Recordless and Agent Market are labelled Partner | Ron's brief; Install buttons are glass, never colored (NDS-42); Agent Market stays off the NEAR AI brand | Accent-colored install buttons; partner apps shown as NEAR AI apps
- 2026-12-07 | The prototype shows no banners, toasts or one-time messages; state changes show in place (Install becomes Installed, Send link becomes Link copied) | Repository rule: no new notices without approval | A confirmation toast after install
- 2026-12-07 | The default app is named NEAR AI Apps Manager | Ron's ruling on the concept canvas | "NEAR AI" alone; "hub"
- 2026-12-07 | Gateway keeps its name and its four tabs (Home, Private AI, Traces, Insights) | Ron's ruling | Renaming it or cutting tabs for the separate app
- 2026-12-07 | Apps Manager is one window: an inset panel card on the left (wordmark, account, Settings, version) and a right area with a title and one list of apps, each row with its action | Ron's ruling, after the Superhuman installer screenshots he attached | Two side-by-side panes with a card grid; menu bar panel only
- 2026-12-07 | Apps Manager lists every partner app (Recordless, Agent Market, NEAR AI Cloud, the phone app) plus Financial Agent | Ron's ruling | A first-wave subset; leaving Agent Market out
- 2026-12-07 | The phone app row offers both Send link and a QR code | Ron's ruling | Link only; QR only
- 2026-12-07 | In Apps Manager every app is its own card (icon tile, name, one line, action); row lists in Gateway and Settings sit inside a card | Ron: bare rows on the window read as floating text | Bare list rows on the pane
- 2026-12-07 | The concept's wordmark is an uploaded asset shown by theme (light and dark lockups), not a relative file path | The relative path did not load on the canvas, so the logo was missing | Inline SVG copy of the wordmark

## 2026-12-08, building the Apps Manager and the standalone Chat natively (branch `ux/apps-manager-chat`)

- 2026-12-08 | A list item that carries an action sits in its own card; rows never sit bare on a window (now a rule in `design/CONVENTIONS.md`) | Ron confirmed the wording | Leaving it as a one-off fix on the canvas
- 2026-12-08 | The Apps Manager and Chat are the Gateway's executable in bundles of their own, told apart by `NearAIAppRole` in Info.plist (`macos/scripts/make-suite-bundles.sh`) | Chat needs the whole app model and core; one binary keeps the upstream chat code unforked and the daily upstream merge small. Claude's choice, not a ruling | Separate SwiftPM executables with the chat views moved into a shared library; thin launcher bundles that only forward to the Gateway
- 2026-12-08 | The three apps share one core: the first to start hosts it and the others attach | It is what `DaemonStartup` already does for a second process, so one sign-in covers all three | A core per app; the Apps Manager with no core and no account line
- 2026-12-08 | Open Apps Manager is in the File menu of the Gateway and Chat, in the Chat sidebar's footer, and in the Apps Manager's own menu-bar panel; each is drawn only while the Apps Manager is installed | Ron: reachable from the menu bar, Applications and every NEAR AI app's File menu; an action that cannot be used is not drawn (2026-10-10) | A disabled menu item when it is missing
- 2026-12-08 | Native Apps Manager window follows the canvas: left panel card (wordmark, "Apps Manager", account, version), right title and app cards built from `GlassIconCard`, glass Open and Install pills | Ron's 2026-12-07 rulings; existing components only | New card component for the list
- 2026-12-08 | Install on the Gateway card opens the Gateway's download page (gateway.near.ai/download/latest) | There is no in-app installer yet; the button keeps the app-wide word Install (2026-10-15). Draft, not confirmed by Ron | A "Download" label; hiding the card
- 2026-12-08 | Recordless, NEAR AI for iPhone and Financial Agent show a "Coming soon" tag and no button; the phone card's Send link and QR code are not built | No address exists for any of them yet, and an action that cannot be used is not drawn. Draft wording, not confirmed by Ron | Buttons that go nowhere; a sample QR code in a real app
- 2026-12-08 | The Apps Manager's left panel has no Settings or Profile link yet | Ron: skip the Settings concept for now | Linking to the Gateway's Settings window
- 2026-12-08 | The Apps Manager has its own menu-bar item (the N mark, no graph) and panel; the Gateway keeps its item and its edge rail unchanged, so both items show while both apps run | Ron: skip Gateway updates for now; moving the item and rail to the background app is that update. Known gap, not a ruling | Hiding the Gateway's item from this branch
- 2026-12-08 | In the Chat app the Monitor launcher card, the Monitor pill, split view, the Tools menu and the coding-tool starter card are not drawn; the sidebar footer gains an Apps Manager link | They open Gateway windows the Chat app does not have; the canvas's Chat sidebar ends with Apps Manager and Settings | Keeping them and opening the Gateway app from each
- 2026-12-08 | Both new bundles use the Gateway's icon and the identifiers `<gateway id>.apps-manager` and `<gateway id>.chat` | No icon or identifier has been decided. Placeholder | Drawing new icons unasked
- 2026-12-08 | The new first run (Welcome, Apps, Gateway, Join, Ready) lives in the Apps Manager and shows in its window until finished once; the Gateway's first run is untouched (Claude's choice, for Ron's walkthrough) | the Apps Manager is what a person installs, and Ron said to skip Gateway updates | a separate 860x760 first-run window as the concept drew; replacing the Gateway's first run
- 2026-12-08 | The Apps step shows Chat and Menu bar only (draft) | Settings is skipped by Ron, and the edge rail still belongs to the Gateway in this build | the concept's three cards (Chat, Menu bar and edge rail, Settings)
- 2026-12-08 | Ready offers Open Gateway when it is installed and Install Gateway (download page) when it is not; first run does not install it itself (draft) | no in-app installer exists yet | installing during first run
- 2026-12-08 | New first-run steps reuse the Gateway first run's backdrop, step thread, mark, title, card fill and sizes (132 and 56 mark, 460 card); no new values | never invent a value | new sizes from the concept canvas
- 2026-12-08 | Attach now opens the dev dry-run store (FFI `tc_daemon_attach`) and retries while the host has not bound its socket | a second NEAR AI app could never reach the first one's core in a review build | leaving Chat disconnected under dry run

- 2026-12-08 | Ron: the new first run reads the terms before the sign-in; a Terms step (the Gateway's reader) sits between Gateway and Join | Ron's answer | terms only in the Gateway's setup
- 2026-12-08 | Ron: someone already signed in goes straight to the list of apps, no first run | Ron's answer | showing the first run to everyone once
- 2026-12-08 | Ron: the Gateway's own first run keeps its Welcome and Join when Gateway is added from here | Ron's answer | skipping them
- 2026-12-08 | Ron: the menu bar and the edge rail are shared across the apps and installed by default with the NEAR AI install; the Apps step's card reads "Menu bar and edge rail" and Ready names both. Moving the rail out of the Gateway is not built yet | Ron's answer | "Menu bar" alone
- 2026-12-08 | Ron: Ready keeps its three buttons | Ron's answer | Open Apps Manager as a link
- 2026-12-08 | Ron: the menu-bar item, its panel and the edge rail move into the Apps Manager. It draws the Gateway's strip and panel with the NEAR AI apps first; the Gateway draws neither while the Apps Manager is installed, and its Settings hides the rail's switch | Ron's instruction; they are shared across the apps | each app drawing its own
- 2026-12-08 | The Gateway and Chat start the Apps Manager in the background when it is not running; that launch has no Dock icon and no window until someone opens the Apps Manager (Claude's choice) | the shared item and rail must be there whichever app was opened first | a separate background helper process
- 2026-12-08 | In the Apps Manager the edge rail is on unless turned off in Settings (Claude's choice, to confirm) | Ron: installed by default, and Ready tells people to use the right edge | off by default as in the Gateway
- 2026-12-08 | A Gateway with no Apps Manager on the Mac keeps its own menu-bar item and rail | the upstream install must keep working | removing them from the Gateway outright
- 2026-12-08 | The Gateway hides its own status item through AppKit rather than not creating it (known shortcut) | its launch work runs in the item's label | moving the launch work out of the label
