# Gold, shops and services (design notes)

Design notes. The whole build order is built: `Campaign.gold`, `Battle.gold`,
`Items.PRICES` (`data/economy.cfg`), `scripts/shop.gd`, and gold and shops in the campaign chapters
(rewards 1000-3000, gold on the thieves and bosses, a gold village in chapters 1
and 3, a gold chest in chapter 5, a map shop in chapter 3, bigger prep stocks from
chapter 3 on).

## Gold

- **Army funds:** one purse for the whole army. In the campaign it's
  `Campaign.gold`, carried from chapter to chapter and saved with the campaign. A
  battle works on its own copy (saved with suspends and rewinds), written back to
  the campaign when the chapter is won; a lost chapter retries with the gold it
  started with, like the army. Test maps start from the level's `"gold"` (0 if
  unset).
- Shown on the prep screen, the Situation screen and in shops.

## Income

| Source | How |
|---|---|
| Chapter rewards | A chapter's `"reward"`: gold added when it's won |
| Villages | A village object's `"gold"`, with or without an `"item"`; looting it instead (the Loot skill) ruins it for its `"loot_gold"` (300 by default) |
| Chests | A chest object's `"gold"`, with or without an `"item"` |
| Enemies carry gold | Roster `"gold"`: when the player's side defeats the unit, the gold goes to the funds. Steal can take it instead (a "Gold" entry in the Steal menu) |
| Selling | Shops buy items back at half their value |

Only the player's side earns gold: a green ally killing a gold-carrying enemy gets
nothing (it isn't your army's purse).

## Prices

- Weapons and items get a `"cost"`: the price of a fresh one. A worn item is worth
  its cost times uses left over max uses (FE); items that never run out are worth
  their cost.
- Selling pays half the value. Items with no cost (quest items) can't be sold.
- Rough scale, GBA-like: Iron weapons 400-500, Steel 600-800, Silver 1500-2000,
  Potion 300, Antidote 450, Small Key 300, Repair Kit 800.

## Shops

- **Prep screen:** a Shop entry. Buy asks who gets the item: the convoy (first, so Z Z
  buys as before) or a unit with room, units who can use it listed first, with the
  chosen one's items and where the purchase goes. Sell sells from the convoy or any
  unit (Q/E), and warns when an item is a unit's last usable weapon (a warning, not a
  block). The stock is the chapter's `"shop"` list (a default list if unset).
- **On the map:** shop objects (`{"type": "shop", "cell", "stock": [...], "keeper"}`,
  drawn like villages) give a unit standing on them a Shop command, which opens the
  shop screen over the map: buy into that unit's inventory (full, or a guest: the
  campaign's convoy; outside a campaign no room means no buying), sell from its
  inventory. Its items stay in view the whole time, with where a purchase would go.
  Buying or selling ends the unit's turn when it leaves; leaving without one goes back
  to the unit menu. The screen says which applies.
- **Bargain** (the Merchant's skill, `buy_discount`): the unit pays 25% less in shops on
  the map, and the stock shows its price (in green when lower). Not in the prep Shop,
  and selling pays the same (`Shop.buy_price`).
- **Convoy on the map** (the Merchant's Inventory, `convoy_reach`): in a campaign, the
  Merchant and the army units next to it get a Convoy command (not guests). Like the
  prep screen's Convoy: the unit's items beside the convoy's, Z puts one in or takes
  one out. Like Trade, it doesn't use up the turn.
- **Comparing (C):** the side panel shows a weapon's details; C switches it to the
  weapon set beside the one a unit holds (its equipped one if it's the same type, else
  its first usable one of the type, else its equipped one): each number, the change, ▲
  better and ▼ worse. On the map, the shopper; on the prep screen, a unit who can use
  it (Q/E for the next).
- **Limited stock:** a stock entry is an item name (no limit) or
  `{"item": name, "count": n}`. What's left counts down as it sells and shows as "2
  left" or "sold out" (greyed). Sold out stays sold out: a map shop's stock lives on
  the map object (saved with suspends and rewinds; a retried chapter starts full), the
  prep shop's is kept per chapter like the Ranch's (`Campaign.shop_offers`) and fills
  again at the next chapter's prep.
- **Keepers:** a shop can have someone running it: a map shop's `"keeper"`, a chapter's
  `"shop_keeper"` for the prep shop: `{"name", "buy", "sell", "repair"}`, the lines
  said on each tab (defaults in `Shop.DEFAULT_LINES`). Its portrait stands up out of
  the shop's top strip (a placeholder with its initial until units have portraits);
  after a purchase or sale the strip says what happened.
- Prices and the funds are shown, with the gold after the highlighted purchase or
  sale; what can't be had is greyed. Both shops are one screen with tabs (Left/Right):
  Buy and Sell, and Repair on the prep screen, with how many of each item the army
  owns and who can use it there.

## Ranches

Shops that sell steeds (`scripts/ranch.gd`). Each steed is a unique mount, so a stock is
rolled once and kept: bought steeds don't come back, and reloading can't reroll them.

- **A stock's spec:** `"mounts"` (set by hand: `species`, `level`, optional `price`, and
  anything a roster mount takes, such as `name`, `gender`, `skills`) and/or `"random"`
  (`{"species": [...], "levels": [lowest, highest], "count": 2 or [1, 2]}`; repeat a
  species for weight).
- **Looks like a shop:** the shop's screen (keeper strip and funds on top, the gold after
  the highlighted purchase), with the steeds on the left and the steed's full record on
  the right. A ranch can have a keeper like a shop (`"keeper"` on a map ranch, inside the
  `"ranch"` spec for the prep screen); it only needs its `"buy"` line (default:
  `Ranch.DEFAULT_LINE`). **C** switches the record to the steed against the mount the
  unit rides now (each stat and MOV, ▲ better, ▼ worse), and back.
- **On the map:** `{"type": "ranch", "cell": ..., "mounts": [...], "random": {...}}`
  gives a unit standing on it a Ranch command, which opens the ranch screen over the
  map. Picking a steed asks, in the same panel: Ride (the unit's mount from now on, as
  the class it picks when there's a choice; the mount it rode goes to the stable) or Send
  to Stable, each saying what it does, or why it can't. X backs out without paying.
  Buying ends the unit's turn, but a steed with Canto can still use the MOV left.
- **Where bought steeds wait:** in `Battle.stable_arrivals`, saved with the battle, until
  the chapter is won. A rewind or a resume gets them right along with the gold.
- **Guests and test maps:** a guest can only send a steed to the stable. A map outside a
  campaign has no stable: steeds can only be ridden there, and not by a unit already
  mounted.
- **Prep screen:** the Ranch entry, from the `"ranch"` spec of the latest chapter so far to
  set one, else the campaign's (neither: greyed). Rolled once per chapter and saved.
  Picking a steed asks who rides it before paying: the stable first, then the units that
  can (with the class each would ride as and where its current mount goes), then the
  rest, greyed with why. A class choice comes after, when there is one; X there leaves
  the steed in the stable.
- **Prices (placeholders):** `[mount_prices]` in `economy.cfg` by species or family, plus
  a quarter per level past the first; a spec's `price` overrides that.

## Services

- **Repair** (the prep screen Shop's third tab) costs the price of the uses it restores: cost times
  missing uses over max uses. Repair Kits stay free to use.

## Build order

1. **Gold:** funds (campaign and battle, saved), prices and item values, income from
   chapter rewards, villages, chests and enemies (and Steal), repair costs, funds on
   the prep and Situation screens.
2. **Shops:** the shop screen, the prep screen's Shop, shop objects and the Shop
   command on maps.
3. **Content:** prices on every item, gold and shops in the campaign chapters and a
   test map.
