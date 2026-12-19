---
title: Sell or List
summary: Every item tooltip tells you whether to sell it to a vendor or list it on the auction house, and how much more the AH pays.
screenshot: img/sell-or-list.png
command: /sol bags | List everything in your bags worth putting on the AH, best first, with totals
command: /sol tags | Tag every bag slot QUEST, EQUIP, USE, KEEP, AH, SELL or JUNK (or tick "Sell tags" beside your backpack)
command: /sol drop | Show your 3 cheapest stacks to destroy for bag space (never quest items, tools, useful consumables or upgrades)
command: /sol keep [item] | Always keep an item (shift-click it); /sol sell [item] never keeps it, /sol auto [item] lets the addon decide again
command: /sol scan | Scan the whole auction house for prices and vendor flips (AH must be open)
command: /sol flips | List auctions you can buy and sell straight to a vendor at a profit, best first
command: /sol flipmin 1 | Only count a vendor flip when one auction makes at least this many silver
command: /sol status | Show your thresholds and where prices come from
command: /sol min 0.5 | Only suggest the AH when a stack beats the vendor by at least this much gold
command: /sol percent 30 | Only suggest the AH when it beats the vendor by at least this percent
command: /sol deposit 15 | AH deposit to assume, as a percent of the vendor price
---

# Sell or List

Hover any item and the tooltip adds one line:

- **List on AH, +12s each**: the auction house pays that much more per item than a vendor, after the 5% AH cut and the deposit. The 10s minimum counts the whole stack, so cheap cloth and herbs still qualify once you have a pile.
- **Vendor it**: not worth the trip.
- **Vendor (bound)**: soulbound or bind-on-pickup, so it cannot go on the AH.

Below it you see the vendor price, the AH price per item, where that price came from and how old it is.

## Bag tags

Tick **Sell tags** beside your backpack (or type `/sol tags`) and every bag slot gets a colored border and label:

- **QUEST** (orange): anything an active quest in your log still asks for (even crafting parts like Copper Modulator), and quest items.
- **EQUIP** (purple): armor or a weapon your class can use that beats what you wear. Rogues are compared by stats: the tooltip shows the item's score next to the worn one, and it must win by 5%. Other classes still compare item level.
- **USE** (teal): scrolls, elixirs and weapon boosts that help your class.
- **KEEP** (blue): profession tools, keys, reagents, the best food, bandage and healing item you carry, and upgrades you can wear within 3 levels (the tooltip says which level). Weaker food, mana drinks on a rogue or warrior, and buffs your class cannot use are judged on price like anything else.
- **AH** (green): worth listing.
- **SELL** (gold): vendor it.
- **JUNK** (gray): gray-quality items.
- No tag: no auction price yet.

The tooltip shows the same verdict, including why an item is a keep.

## How rogue gear is scored

One attack power is worth 1 point. Agility 1.9, strength 1, stamina 0.4, main hand damage per second 14, off hand 7, plus hit, crit, expertise and haste. The weights are published level 60 numbers from [Timesaver](https://timesaver.gg/guides/wow-forever/rogue/combat/stats), [MythicSim](https://mythicsim.com/wow-forever/stat-priority/combat-rogue) and [WoW Handbook](https://wowhandbook.com/classes/rogue/stat-priority/); percent hit and crit are scaled down to your level. Weapons faster than 2.0 are only compared with your off hand. Proc effects and set bonuses are not scored. Stats are read from the English tooltip.

## Vendor flips

Open the auction house and type `/sol scan`. Besides saving prices, the scan checks every auction against the price a vendor pays for it. Any auction whose whole stack sells to a vendor for at least 1 silver more than its buyout (change it with `/sol flipmin`) is a flip: buy it, sell it to any vendor, keep the difference. Each auction fills one bag slot, so the minimum is per bag slot. Your own auctions are skipped.

When the scan ends it prints how many flips it found and their total profit; `/sol flips` lists the best 15 with links, buyout, vendor price and profit. Search the item's name on the AH to buy it.

## Where prices come from

1. **TradeSkillMaster** (best, no work): install the TSM addon and the TSM desktop app; prices update by themselves. It uses the lowest of TSM's market value, the cheapest current listing, the recent price and the vendor's buy price (nobody pays more on the AH than a vendor charges). Anything that expired on the AH 2 or more times since its last sale is marked Vendor it.
2. **Auctionator**: uses prices Auctionator saved while you browsed the AH.
3. **Its own scans**: every AH page you browse is remembered, and `/sol scan` scans everything at once.

Opening a vendor also prints how many stacks in your bags are worth more on the AH.

When your bags drop to 2 or fewer free slots, or the game says "Inventory is full", it prints your 3 cheapest stacks (stack size times the better of vendor and AH price) and tags them **DROP 1** to **DROP 3** (red) in your bags, even with Sell tags off. Quest items, tools, useful consumables, reagents and upgrades are never suggested. `/sol drop` shows the same list any time.

## Install

Download `SellOrList.zip` from the latest release, unzip it into `World of Warcraft\_forever_\Interface\AddOns`, restart WoW, and make sure "Sell or List" is ticked in the AddOns list.
