# Pal Lens HUD (v1.0)

A UE4SS Lua information HUD for Palworld 1.0, drawn with the HUD Canvas. A compact card appears above the Pal under your crosshair: always, only while holding Alt, or only while aiming (configurable).

**What the card shows:**
- identity and status, HP, and raw ATK/DEF/work speed;
- separate IVs;
- passives, with green or red rank arrows;
- active skills and work suitability;
- drops, how many you own, and capture progress.

## Code

| File | Responsibility |
|---|---|
| `PalLens/Scripts/main.lua` | Lifecycle, hooks, hotkeys, target acquisition and the per-frame draw loop |
| `PalLens/Scripts/target_reader.lua` | Finds the Pal under the reticle and keeps the target stable while aiming |
| `PalLens/Scripts/pal_data_reader.lua` | Reads stats, IVs, passives, skills and work suitability from live UObjects and the game's DataTables, with `pcall`/`IsValid` guards and per-world caching |
| `PalLens/Scripts/ui_renderer.lua` | Layout and Canvas drawing: projection above the target with a fixed-position fallback, smoothing and clamping, fading, text fitting and abbreviation |
| `PalLens/PalLens.userconfig.lua` | User settings (display mode, positions, hotkeys F4/F5/F6, diagnostics) |

**Performance.** DataTables, localized names and ownership results are cached. The per-frame path is limited to input, visibility, projection, smoothing and drawing. Failed projections are retried at most four times per second.

## Experimental: Unreal Editor plugin (C++)

`experimental-editor-plugin/PalLensEditorBuilder` is an Unreal Editor plugin for the Palworld modding kit (UE 5.1). It exposes `UPalLensBuilderLibrary::BuildHybridTestAssets()`, which generates the widget and mod-actor Blueprints for a UMG version of the HUD from code. That hybrid version was tested but not released. Source only: no binaries or cooked assets.

## Install

Copy `PalLens/` into `Palworld\Pal\Binaries\Win64\ue4ss\Mods\` (UE4SS required). F4 cycles the position mode, F5 reloads the settings file and F6 cycles the display mode.
