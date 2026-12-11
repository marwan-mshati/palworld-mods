# Palworld Mods (UE4SS Lua and PalSchema)

Mods for **Palworld 1.0**, a shipped Unreal Engine 5 game: runtime gameplay and UI mods in Lua on top of [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS), and data-driven balance overhauls in [PalSchema](https://github.com/Okaetsu/PalSchema) JSON, several of them produced by Node.js generators. The work centres on **engineering against a live engine without its source**: locating the right UObjects and functions at runtime, hooking them safely, degrading gracefully when objects disappear, and validating every data change against the game's own tables.

| Mod | Type | Version | What it does |
|---|---|---|---|
| [Pal Lens HUD](pal-lens-hud) | UE4SS Lua (Canvas HUD), plus a C++ editor-plugin experiment | 1.0 | A compact information card over the Pal under the crosshair: HP, ATK/DEF/work speed, IVs, passives with rank arrows, active skills, work suitability, drops, owned count, capture progress |
| [Wild Egg Grabber](wild-egg-grabber) | UE4SS Lua, with an offline test harness | 1.0.0 | Automatically collects nearby wild Pal eggs (and optionally breeding-farm eggs) with inventory-space checks, rarity filters and pickup confirmation |
| [Palbox Teams / Command Center](palbox-teams) | UE4SS Lua (UMG widget work), with validation scripts | 1.3 | Persistent named Pal groups in the Palbox: multi-select, badges, group sorting, per-group protection flags, and a hotkey to open the Palbox at a base |
| [Complete Progressive World Loot Overhaul](world-loot-overhaul) | PalSchema JSON, Node.js generator | Main, 3x, 5x | A rules-driven sparse patch of about 5,700 loot-table rows. Yields grow by region (about 1.5x early to 2x late), and single-copy gear is protected |
| [Complete Expedition Overhaul](expedition-overhaul) | PalSchema JSON, Node.js generator | 0.1 | Removes element requirements from expeditions, halves their base duration and doubles stackable rewards |
| [Complete Progressive Merchant Overhaul](merchant-overhaul) | PalSchema JSON | 0.1.0 | A progression-tiered rewrite of merchant stock, including a fix for Arena implants the game could not use |

## Engineering highlights

- **Defensive runtime code.** UE4SS exposes live engine objects that can become invalid at any frame. The Lua code wraps reads in `pcall`, checks `IsValid()`, caches DataTable lookups, and keeps per-frame work to drawing, projection and input.
- **Performance budgeting.** Pal Lens caches DataTables, localized names and ownership results once per world, and throttles failed screen-projection retries to four per second instead of retrying every frame.
- **Testing without the game.** Wild Egg Grabber and Palbox Teams have offline harnesses (`tools/`) that run the mod's Lua inside [Fengari](https://github.com/fengari-lua/fengari) (a Lua VM in JavaScript) against mocked UObjects, so behaviour and UI layout are checked across resolutions before testing in game.
- **Generated data instead of hand edits.** The loot and expedition overhauls are produced by Node.js generators that read the game's DataTables, apply declarative rule files (`loot_rules.json`, `expedition_rules.json`) and emit minimal patches that change only the fields they need.
- **Engine tooling.** An Unreal Editor C++ plugin (`pal-lens-hud/experimental-editor-plugin`) generates widget and mod-actor Blueprints in the Palworld modding kit from code, for a UMG version of the HUD.

## Development approach

The mods were built with **AI coding agents working under my direction**. I defined the goals and design, researched the game's runtime behaviour and data, tested every build in game and made the release decisions; much of the code was drafted by the agents and refined through that test-and-fix loop.

## Requirements and installation

- Palworld 1.0 on Windows (Steam) with a Palworld-compatible **UE4SS** build (developed against UE4SS v3.0.1). The JSON mods also need **PalSchema**.
- Lua mods: copy the mod folder (for example `PalLens/`) into `Pal\Binaries\Win64\ue4ss\Mods\`.
- PalSchema mods: copy the mod folder into `Pal\Binaries\Win64\ue4ss\Mods\PalSchema\mods\`.
- Each folder's README has the details. The mods target single-player and the host of a co-op world.

The repository contains original mod source, generators and test tooling only; no game assets or extracted game data are included. The generators run against a local DataTable export from a licensed copy of the game, and the validation scripts need `fengari` from npm.

## Licence and disclaimer

All rights reserved; no open-source licence is granted. Please ask before redistributing. Palworld is a trademark of Pocketpair, Inc. These are unofficial fan mods, not affiliated with or endorsed by Pocketpair.
