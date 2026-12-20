# Corner Shift · We Bought the Worst Store

A Roblox co-op shop game for one to four players. Open the market, manage a shared register and stockroom, and decide whether to save frozen stock or serve the rush. Closing unlocks store upgrades and the next shift, with different customer waves. Opening cash is the receipt baseline; tips, daily-goal rewards, and overhead are included. Later shifts rotate spill cleanup, inspection, breaker outage and bulk orders.

## Development

- Rojo 7 uses `default.project.json` at the repository root. The branch contains Luau sources and runtime-generated models; no place file or installer is required.
- The world and HUD are generated when Play starts. The project adds named script folders and a named lighting effect. Use a clean/open place without leftover non-Rojo planet or installer objects. Managed planet files are absent from this tree.
- In Studio, progress stays in memory and no DataStore API calls are made. In a published place, the private-server owner (or first admitted player when there is no private owner) owns the shared shop. Only completed shifts and between-shift purchases persist. There is no cross-server live sync; a competing write or an unavailable service moves the run to session-only mode. Start a fresh server when using a different host.
- Server prompt handlers validate participation, character, cooldown, distance, and line of sight. Open the upgrade catalog at the service desk or from the closing HUD. A buy button sends just its upgrade ID to the server. The server checks the closed phase, player eligibility, distance, line of sight, and a separate purchase cooldown before applying the shared catalog rules. Ownership and cash are shared. Published version-one profiles keep any cooling kit and express checkout already purchased.

## Offline check

- With Node.js 22+, run `npm ci` once, then `npm test` before syncing. It compiles all Luau sources and catches syntax errors that prevent the map from loading. Studio Play still checks engine behavior and physics.

## Studio checks

1. Sync the project and Play. Verify the character appears alive on the shop floor. Reset the character, then check that it respawns inside the shop and can use the shift board. Verify native prompts on desktop and touch and check Output for server errors.
2. Run a full shift. Serve a frozen order; during the breakdown, transfer stock, call service, and check the final receipt. Compare a run that lets stock spoil.
3. Open the catalog from the receipt and from the service desk. Purchase one upgrade near the desk, then reopen, and check changes in customer volume and checkout timing. In a four-client Play session, verify the receipt and stock are shared, action feedback is private, and rapid simultaneous checkout cannot sell the same order twice.
4. Check storefront, customer silhouettes, and native prompt readability on desktop and phone. In a short landscape touch viewport, minimize the shift ticket and check that the timer, stock, freezer status, and next order stay legible. Test on a real phone before making performance claims.
5. Verify persistence separately in a test publish. Finish a shift, purchase an upgrade, then rejoin a fresh server with the same owner. Studio intentionally does not exercise live saves.

## Shop growth, cars and gems
- Service desk (Phone prompt, closed phase): tabs for Upgrades, Hire staff and Expand shop. Floors 2 and 3 are built on the shop when bought and add storage, rent and (floor 3) $1 per order.
- Car dealer (sidewalk west of the shop): cars cost gems. Gems are sold for Robux through developer products.
- To sell gems: create three developer products in Creator Hub (Monetization, Developer Products), then put each product id in `src/shared/GarageCatalog.luau` (`productId`). Packs with id 0 show as "Not set up yet" and charge nothing.
- Gems and cars save per player in the `CornerShift_Garage_v1` DataStore. Studio sessions start with 150 test gems and do not save.
