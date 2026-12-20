# BUILD A PLANET / Development progress

## Playable scope

- Cosmic Rock → World Awakening → Nature → Life → First Civilization → Medieval. The initial orbit view starts facing the starter tree; mobile has a safe-area HUD, pinch/drag controls and forgiving crystal selection. The starter terrain uses different detail budgets for touch-first and pointer clients.
- The Life stage adds animated land, air and near-surface aquatic wildlife and opens up timed exploration. The wildlife atlas is bilingual. Discoveries and in-flight expeditions survive through the existing profile saves. Focused worlds display a bounded selection rather than simulating every creature on every planet. The attached `Planet-Animals-Pack.zip` provided the 50 model templates; no gallery scripts or place from the archive are loaded into the game.
- First Civilization builds a village on seeded land. Choose terrace farms, a trade harbor or a windmill to boost Matter production; any two projects plus Matter unlock Medieval. Stone houses and keeps appear without moving the original planet geography. Projects persist and are visible when visiting a neighboring world.
- Modern, Future, Space and Galaxy eras remain to be built. Later era systems, wider multiplayer, events, and ship content are outside this update. No purchases are connected.

## Design references

Lifetime visits as displayed by Rolimon’s when checked on 2026-12-20. These indicate reach, not that an individual feature caused the visits.

| Roblox reference | Visits | What informed this build |
| --- | ---: | --- |
| [Grow a Garden](https://www.rolimons.com/game/126884695634066) (adjacent genre) | 36,071,498,130 | Make discoveries collectible and let progress continue during an absence. |
| [Planet Evolution: Idle Clicker](https://www.rolimons.com/game/18269190221) | 17,400,575 | Give active collection a clear next milestone and pair it with bounded passive income. |
| [be a planet](https://www.rolimons.com/game/11848492724) | 14,145,315 | Treat life as a milestone the player can see on the planet. |
| [Planet Simulator](https://www.rolimons.com/game/3686253681) | 13,913,751 | Make the planet's silhouette and upgrades communicate ownership and growth. |
| [Planet Oof](https://www.rolimons.com/game/9943374061) | 6,699,424 | Keep visual change central to each stage, rather than relying on a larger score. |

## Studio acceptance checklist

1. Sync `src` via `default.project.json`. Confirm `ReplicatedStorage/Shared/Assets/Wildlife` contains the models before using Play. No separate gallery import or Roblox asset IDs are needed.
2. Use Device Emulator in phone portrait and landscape. The starter tree and planet should be visible at spawn. Drag, pinch, tap crystals and scroll the atlas; an atlas gesture should not rotate the camera. Rotate the device and confirm basic actions stay inside the safe area.
3. Play through to Life and confirm animal placement and motion at land, shoreline and sky. Visit a neighbor and return home; make sure wildlife switches with the focused world and only the owner's crystals can be harvested.
4. Begin an expedition, leave before it finishes, and return after the timer. Use a private test place with DataStores available. Claim once and verify the next login retains the species and cannot claim the same expedition again.
5. Reach First Civilization, buy two different projects and evolve to Medieval. Verify the project cannot be bought twice, appears near the settlement or coast, and persists after rejoining.
6. Profile frame time on a real phone, including the first evolution, visiting a Life world, and opening the atlas. Syntax and mock server checks do not verify Roblox rendering, performance or DataStores in a real place.
