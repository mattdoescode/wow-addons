# wow-addons

WoW Forever addons plus an auto-updating character website.

- `addons/SellOrList`: item tooltips say whether to vendor an item or list it on the auction house (TSM or Auctionator prices, or its own scans). `/sol` for commands.
- `addons/InventoryReporter`: saves every character's bags, bank, gear, stats, talents, skills, reputations, quests and gold on logout or `/reload`.
- `sync/sync.py`: watches the Inventory Reporter SavedVariables file and pushes `docs/data.json`; run `python sync/sync.py --once` for a single pass, or `pythonw sync/sync.py` from a Startup shortcut to keep it running.
- `docs/`: the static site served by GitHub Pages; open `?sample=1` to preview with sample data.

The game's AddOns folders for both addons are directory junctions to `addons/`, so edits here load on the next `/reload`.
