# Complete Progressive Merchant Overhaul (v0.1.0, experimental, PalSchema)

A hand-authored rewrite of merchant stock (`DT_ItemShopCreateData`), with progression tiers. It clears each shop's vanilla product list and replaces it with a curated one.

v0.1.0 fixes a problem users reported: several Arena Merchant implants could be bought but never appeared at the Surgery Table. I audited the full implant inventory against the game data. Unsupported permanent versions are replaced by the game's disposable versions. Special-trait implants with no Surgery Table procedure in the current game data are removed.

Install: copy `CompleteProgressiveMerchantOverhaul/` into `Palworld\Pal\Binaries\Win64\ue4ss\Mods\PalSchema\mods\` (UE4SS and PalSchema required).
