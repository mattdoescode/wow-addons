---
title: Inventory Reporter
summary: Saves every character's bags, bank, gear, stats, talents, spellbook, skills, reputation, quests and gold so they can be shown on your own character website.
screenshot: img/inventory-reporter.png
command: /invreport | Save a snapshot and reload the UI so the website updates now
command: /invreport help | Show what the addon saves and when
---

# Inventory Reporter

WoW only lets addons write to disk on logout, `/reload` or exit. Inventory Reporter keeps an up-to-date snapshot of each character you log in, and the game writes it out at those moments.

Whenever you open a trainer, chat lists exactly what you can learn there right now and the total cost, so you never have to scan the list yourself.

Saved per character: full name (first name and surname on Forever), level, race, class, guild, XP and rested XP, gold, zone, time played, stats, talents, every spell and rank in your spellbook, what the last class or profession trainer you opened still offered (available, too low level, or already known), skills and professions, every recipe in each profession window you open (known or not, with its skill-up colour), whether you know key profession spells (Basic Campfire, smelting, engineering and bandage recipes), which addons loaded, what is on every action bar slot, reputation, quest log (in-progress quests with objective progress), every completed quest, equipped gear with durability, every bag (with the bag names) and the bank (open the bank once to save it). Each item includes its tooltip text, its icon, vendor price, its TSM market value when TradeSkillMaster is installed, and the Sell or List verdict (judged per stack) when that addon is installed.

On login it creates an **Update Site** macro (`/invreport`). Type `/macro`, drag "Update Site" from General Macros onto an action bar, and press it whenever you want your website current. Closing the game also saves; if WoW has already unloaded your bags by then, the addon keeps the last full snapshot instead of saving an empty one.

## Troubleshooting

- **Site shows old layout:** GitHub Pages caches page files for up to 10 minutes. Press Ctrl+F5. Character data always loads fresh.
- **Changes to the addon not showing up:** WoW runs the addon version it loaded at your last login or `/reload`, so the first save after an update still uses the old version. Press Update Site twice.
- **A tab is empty:** open the Debug tab on the site. Any section the client could not read is listed there with the reason.

## Install

Download `InventoryReporter.zip` from the latest release, unzip it into `World of Warcraft\_forever_\Interface\AddOns`, restart WoW, and make sure "Inventory Reporter" is ticked in the AddOns list.

To show the data on a website of your own, follow "Get your own character site" on the addons page.
