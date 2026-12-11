# Changelog

## v1.0.0 — December 6, 2026

- First public release. Wild collection is enabled by default. Farm collection and debug logging are disabled by default. Both collection radii default to 50 metres and can be configured independently.
- Carries forward the v0.1.5 pickup logic. It checks the live party for Grintale, verifies free Common inventory slots, and confirms each pickup before collecting another egg. Vegetable Cake eggs are collected one spawned egg at a time.
- Preserves the 15-second startup warmup after the world and player are ready. Includes documented AutoHatch limitations for shared farm eggs and inventory transfers.
- Functional runtime testing passed at 25 metres. Automated tests passed the 50-metre boundaries. In-game performance at 50 metres was not measured.

## Experimental builds

- **v0.1.5** Reads the live party before each pickup so the slot requirement can change when Grintale joins or leaves.
- **v0.1.4** Uses one slot for normal eggs when the bonus can be ruled out, with extra capacity for the native bonus or a verified modified quantity.
- **v0.1.3** Verified wild egg provenance, source item, Common inventory destination, and native pickup receipt. Confirmed working wild-collection baseline.
- **v0.1.0–v0.1.2** Initial collector and diagnostics for the timer, world readiness, egg discovery, and inventory checks.
