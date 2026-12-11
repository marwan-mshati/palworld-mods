# Complete Expedition Overhaul (v0.1, experimental, PalSchema)

This mod changes three things about expeditions:

- any Pal can join, regardless of element;
- the base duration is halved;
- eligible stackable rewards are doubled.

Reward chances, power requirements and unlocks stay vanilla.

| Path | Contents |
|---|---|
| `tools/generate_mod.js` | Node.js generator. It reads the expedition DataTables from a local game export (not included), applies the rules and writes the patch and the README |
| `tools/expedition_rules.json` | The rules (duration factor, reward multiplier, exclusions) |
| `CompleteExpeditionOverhaul/raw/CompleteExpeditionOverhaul.json` | The generated PalSchema patch |
| `CompleteExpeditionOverhaul/README.txt` | The player-facing description and compatibility notes |

Install: copy `CompleteExpeditionOverhaul/` into `Palworld\Pal\Binaries\Win64\ue4ss\Mods\PalSchema\mods\`.
