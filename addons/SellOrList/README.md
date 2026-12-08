---
title: Sell or List
summary: Every item tooltip tells you whether to sell it to a vendor or list it on the auction house, and how much more the AH pays.
screenshot: img/sell-or-list.png
command: /sol bags | List everything in your bags worth putting on the AH, best first, with totals
command: /sol drop | Show your 3 least valuable stacks (quest items skipped) so you know what to drop when bags are full
command: /sol scan | Scan the whole auction house for prices (AH must be open; only needed without TSM or Auctionator)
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

## Where prices come from

1. **TradeSkillMaster** (best, no work): install the TSM addon and the TSM desktop app; prices update by themselves.
2. **Auctionator**: uses prices Auctionator saved while you browsed the AH.
3. **Its own scans**: every AH page you browse is remembered, and `/sol scan` scans everything at once.

Opening a vendor also prints how many stacks in your bags are worth more on the AH.

When the game says "Inventory is full", it prints your 3 least valuable stacks (stack size times the better of vendor and AH price) so you know what to drop. `/sol drop` shows the same list any time.

## Install

Download `SellOrList.zip` from the latest release, unzip it into `World of Warcraft\_forever_\Interface\AddOns`, restart WoW, and make sure "Sell or List" is ticked in the AddOns list.
