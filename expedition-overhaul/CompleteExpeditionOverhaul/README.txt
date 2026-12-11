Complete Expedition Overhaul v0.1 EXPERIMENTAL

DESCRIPTION

Complete Expedition Overhaul improves Palworld expeditions by removing element
requirements, cutting base expedition duration in half, and doubling eligible
stackable expedition reward quantities.

MAIN FEATURES

* Any Pal can be used regardless of element.
* Base expedition duration is reduced by 50 percent.
* Eligible stackable expedition reward quantities are exactly 2x vanilla.
* Reward chances remain vanilla.
* Blueprint summon-component rewards remain vanilla.
* Expedition power and Pal-count requirements remain unchanged.
* Expedition unlocks and progression remain unchanged.

COMPATIBILITY

* Modifies DT_CharacterTeamMissionDataTable.
* Modifies expedition rows in DT_ItemLotteryDataTable.
* May conflict with other PalSchema mods modifying the same expedition mission
  or reward rows.
* Do not install another expedition booster at the same time.
* Matching files are recommended for the host/server and connected clients.
* Dedicated-server behavior is not yet confirmed.

REQUIREMENTS

* Palworld
* UE4SS
* PalSchema

INSTALLATION

Copy the CompleteExpeditionOverhaul folder into:

Palworld\Pal\Binaries\Win64\ue4ss\Mods\PalSchema\mods

IMPORTANT

* Finish or record active expeditions before installing or removing the mod.
* Existing active expeditions may retain their previously calculated completion
  time.
* The mod does not add a remote expedition menu, timer HUD, Claim All, Repeat
  Expedition, or notifications.
* Those runtime features remain deferred until Palworld's native station model
  and request functions can be verified safely.

FEEDBACK AND SUPPORT

When reporting a problem, include:

* Expedition name
* Team elements
* Displayed duration
* Actual completion duration
* Rewards received
* Single-player, host, client, or dedicated-server environment
* Relevant UE4SS or PalSchema logs
