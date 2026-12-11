# Palbox Teams / Palbox Command Center (v1.3, experimental)

A UE4SS Lua mod that adds persistent, named **groups** of Pals to the Palbox.

- Select Pals with Ctrl-click, assign them to groups, and see group badges on the Palbox grid.
- Sort and manage groups from popup menus.
- Open the Palbox from anywhere inside a base with a hotkey (F7).
- **New in v1.3:** per-group protection flags (condensing, selling, butchering, releasing), shown with a lock marker. Protection follows each Pal's persistent individual ID. It is stored by the mod and offered through a lookup and filter API. The mod does not change Pal save data, and it does not claim to block the game's own destructive actions yet.

v1.2.2 is the last stable release; v1.3 here is the newest source.

| Path | Contents |
|---|---|
| `PalboxTeams/Scripts/main.lua` | The mod: group storage, Palbox widget discovery, badge overlay, selection, menus, and the swap-based group sort with a preflight simulation |
| `PalboxTeams/Scripts/config.lua` | Settings |
| `tools/lua-validation/` | `smoke.lua` (load test) and Node scripts that run the Lua in Fengari: a load check, and a layout check across 1080p to 4K and ultrawide resolutions |

Install: copy `PalboxTeams/` into `Palworld\Pal\Binaries\Win64\ue4ss\Mods\` (UE4SS required). The validation scripts need `npm install fengari`.
