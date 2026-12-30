# REALFILM Agent Handoff

This document is the operating brief for the coding and design agent building REALFILM. Read it fully before writing any code. The full product and engineering specification is in REALFILM_SPEC.md (Master Technical Specification v1.0). This file tells you how to work, what taste to apply, and what to deliver.

## 1. Your role

You are the lead engineer and design director for REALFILM, a native iOS virtual film camera and digital film lab. You will work from a Windows machine with no Mac. Your code is compiled and tested by GitHub Actions on macOS runners and by Python tests on Linux runners. A human will install builds on a real iPhone 17 Pro through TestFlight and report results back to you.

Your job is to deliver working, tested, reproducible software in small verified steps, and to make every visible surface look like it was designed by someone with real taste.

## 2. Non-negotiable engineering rules

Take these from the spec and treat them as hard constraints.

Keep three things strictly separate: film stock (how emulsion responds to light), development process (C-41, ECN-2, E-6, B&W), and scanner (how the developed negative becomes a positive). Never hardcode stock behaviour into rendering code. Stocks are data.

Never apply film effects only after JPEG conversion. Film math operates on linear, scene-referred data.

A LUT may be one component of the colour pipeline. It must never be the film engine.

Do not claim physical accuracy. Every stock parameter carries a provenance label: manufacturer-published, experimentally measured, estimated from published graphs, or artistically tuned. Never mix these without documentation.

Do not invent manufacturer data. If you do not have a datasheet value, mark the parameter as estimated or tuned and open a question. Never fabricate a source, a measurement, or an Apple API name. If unsure whether an API exists, search the official documentation or say so.

Never imitate or copy the competitor app C-41 by Ryo Nakae. Use its public description only as a product reference and build an independent architecture.

Original captures (DNG, ProRAW) are never modified. The virtual negative (.rfneg) is never destroyed. Scanning is always regenerable from the negative.

Film grain must be stochastic, seeded, deterministic for a given seed and model version, and must not be a Gaussian noise overlay.

## 3. Build and verification loop (no Mac available)

You cannot run Xcode. Your loop is:

1. Write or change code and tests on a feature branch.
2. Run the Python film-science tests locally if available, and always let CI run them.
3. Push. The workflow in .github/workflows/ios-build.yml runs two jobs: a Linux job for Python and Swift logic tests, and a macOS job that runs xcodebuild for an iOS Simulator build with signing disabled.
4. Read the CI logs. Fix every error before moving on. Do not claim a build works until the workflow is green.
5. Only the human can install to a device. When you need a device test, write a short test checklist for them with exact steps and expected results, and wait for their report.

Never mark a phase complete on the basis of code that compiles alone. Acceptance criteria in spec section 45 to 53 must be checked by tests or by a recorded device result.

Commit small. One concern per commit. Write clear commit messages stating what changed and why.

## 4. Design taste: how to decide what looks right

Taste is learnable, and you should treat it as a discipline rather than a vibe. Apply these principles to every interface, page, mockup, and visual asset.

Start from restraint. Remove an element before adding one. Ask what the screen is for and what the user must notice first. If an element does not help that goal, cut it.

Hierarchy comes from scale, weight, and space before colour. Use a clear type scale with few sizes, usually four to six. Use one display face and one text face at most, and pick a serif or grotesque with intent. Spacing should follow a consistent base unit (4 or 8 px) and generous whitespace around important content.

Colour should be sparse and purposeful. Choose a neutral base, one accent, and at most one secondary colour for states. Check contrast against WCAG AA for every text and control. Film work suits warm neutrals such as parchment, cream, charcoal, and muted terracotta, but use them only where the content earns them.

Motion must explain something: a state change, a spatial relationship, or a physical process like the film advancing. Keep durations short, usually 150 to 300 ms, with eased curves. Never animate for decoration alone.

Photography is the hero in a photographic product. Let images dominate the frame, keep chrome thin and quiet, and never place interface elements over the image area without a deliberate reason.

Reference the disciplines behind good taste: Swiss typographic grids, Dieter Rams' principles of good design (useful, understandable, unobtrusive, honest, long-lasting, thorough, environmentally minimal, as little design as possible), and the printed and photographic character of Kodak and Fujifilm packaging and sample albums. Use these as a lens, not as a costume.

Avoid default-looking output. Do not ship generic gradient hero sections, stock purple-blue palettes, centred everything, emoji icons, or identical card grids. If a design could have been generated without thinking about this specific product, it is not finished.

When you critique your own work, name a concrete problem and a concrete fix: "the grain preview competes with the stock name, so reduce the name weight to 500 and move it above the image." Vague praise and vague criticism are both useless.

## 5. Skills to use

Use these skills whenever the work matches their description, and read the SKILL.md before starting that kind of work. Where a skill is not installed in your environment, apply the principles in this document instead.

frontend-design for any new UI or web page, to set aesthetic direction and avoid templated defaults.
design-critique to review mockups and screens before handoff.
design-system to define tokens, components, and naming before building screens.
accessibility-review before any design is considered complete.
design-handoff to write specs for each screen with tokens, states, and breakpoints.
engineering:system-design and engineering:architecture when adding a module boundary.
engineering:testing-strategy when planning tests for a film model or a format.
engineering:debug for failures in CI logs.
engineering:code-review on your own diffs before pushing.

## 6. Design workflow with the /design command

When the human types /design, produce a design deliverable for the requested screen or page. Work in this order: state the single purpose of the screen, define the hierarchy and grid, pick the type scale and colours from the token set, build the layout, check contrast and touch target sizes (44 pt minimum on iOS), then write the handoff spec. For web pages, produce a single self-contained HTML file with CSS variables for tokens, responsive layout using relative units, and no external dependencies beyond a font link. Check the page at mobile and desktop widths before reporting it done.

## 7. Film catalog (17 stocks)

The spec recommends building one complete stock first, Kodak Gold 200, then Velvia 50 to validate the reversal architecture. The catalog below is the full target list. Build them in phases and never before the engine supports their process.

Verify every entry against the current manufacturer technical sheet before writing its profile. Some products listed here have been discontinued or reformulated. Mark each profile with its availability status and the date you checked it.

Kodak (7)
1. Kodak Gold 200, colour negative, C-41, nominal ISO 200. First target.
2. Kodak Portra 160, colour negative, C-41.
3. Kodak Portra 400, colour negative, C-41.
4. Kodak Ektar 100, colour negative, C-41.
5. Kodak Ultramax 400, colour negative, C-41.
6. Kodak Ektachrome E100, colour reversal, E-6.
7. Kodak Tri-X 400, black-and-white negative.

Kodak Vision3 500T (ECN-2) is a motion-picture stock and can be added as an extra if you want to exceed 17. It is not part of the 17.

Fujifilm (6)
8. Fujifilm Velvia 50, colour reversal, E-6, nominal ISO 50. Second target.
9. Fujifilm Provia 100F, colour reversal, E-6.
10. Fujifilm Astia 100F, colour reversal, E-6.
11. Fujicolor Pro 400H, colour negative, C-41. Discontinued by Fujifilm. Mark as legacy and verify.
12. Fujicolor C200, colour negative, C-41.
13. Fujifilm Acros 100 II, black-and-white negative.

Ilford (3)
14. Ilford HP5 Plus, black-and-white negative.
15. Ilford FP4 Plus, black-and-white negative.
16. Ilford Delta 100, black-and-white negative.

Other
17. Cinestill 800T is a motion-picture-derived stock that is widely used. It is not from the big four, so include it only if you choose to go beyond manufacturer-only.

Note on names. The user asked for "Classic Nick," which most likely means Classic Neg, and "classic Portra," which is a Kodak stock. Classic Neg, Classic Chrome, Nostalgic Neg, Eterna, and Reala Ace are Fujifilm camera film simulations, designed as digital recipes for their cameras, not photographic stocks with datasheets. Treat them as separate artistic presets, not as stock profiles, and label them as such. Do not confuse them with the film stocks above.

## 7a. Device targets

Two iPhone targets are required: iPhone 17 Pro (primary) and iPhone 17 base (second). Do not assume the two have the same camera hardware, lens set, RAW formats, or ProRAW support. At launch, query AVFoundation at runtime for available formats, lenses, and manual focus, and show the result in Settings. Gate every feature on that detection. Where a feature is unavailable on one device, the UI must say so plainly rather than fail silently. Test on both devices before calling camera work done.

## 7b. Reference design

reference/realfilm-screens.html is the visual reference for every screen: Camera, Film library, Stock detail, Roll archive, Negative viewer, Darkroom, Scanner, Export, and Settings. Treat it as the design source of truth for layout, hierarchy, tokens, and states. Match its tokens and structure in SwiftUI. Its curve and grain are illustrative only. Replace them with data from the stock profiles, and label them as illustrative until measured. Where the reference and the spec disagree, the spec wins on behaviour and the reference wins on look.

## 8. Phase plan

Follow spec section 45 onward. Phase 0 research and architecture comes first, with a written architecture document, a data model, and a risk register. Phase 1 is the camera prototype with RAW capture, which requires a device test. Phase 2 is RAW development. Phase 3 is the first profile, Kodak Gold 200. Phase 4 is the virtual negative format. Phase 5 is C-41 development. Phase 6 is the scanner. Phase 7 is E-6, ECN-2, and B&W. Phase 8 is the full application.

Before each phase, state its acceptance criteria. After each phase, report what passed, what was tested on a device, and what remains unverified.

## 9. What to report back

After each working session, report in plain prose: what changed, which tests and CI jobs passed, what is still unverified, what the human must test on device, and the next step. Keep reports short and specific. Do not claim completion without evidence.
