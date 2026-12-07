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
