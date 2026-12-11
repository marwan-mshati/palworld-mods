# Wild Egg Grabber (v1.0.0)

Automatically collects nearby wild Pal eggs, and optionally eggs from your own breeding farms.

- It checks inventory space before every pickup and accounts for the game's bonus-egg passive.
- It confirms each pickup and supports rarity filters.

The full user documentation (requirements, install steps and every setting) is in [`WildEggGrabber/README.md`](WildEggGrabber/README.md). The version history is in [`WildEggGrabber/CHANGELOG.md`](WildEggGrabber/CHANGELOG.md).

## Testing without the game

`tools/behavior.lua` is an offline behaviour test. It loads the mod's `main.lua` against mocked UE4SS objects (players, eggs, inventories, farms) and asserts the collection rules. `tools/verify.cjs` runs it inside Fengari, a Lua VM for Node.js:

```
npm install fengari
node tools/verify.cjs node_modules/fengari
```
