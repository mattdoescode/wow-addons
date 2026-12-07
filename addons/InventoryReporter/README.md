---
title: Inventory Reporter
summary: Saves every character's bags, bank, gear, stats, talents, skills, reputation, quests and gold so they can be shown on your own character website.
screenshot: img/inventory-reporter.png
command: /invreport | Save a snapshot and reload the UI so the website updates now
command: /invreport help | Show what the addon saves and when
---

# Inventory Reporter

WoW only lets addons write to disk on logout, `/reload` or exit. Inventory Reporter keeps an up-to-date snapshot of each character you log in, and the game writes it out at those moments.

Saved per character: name, level, race, class, guild, XP and rested XP, gold, zone, time played, stats, talents, skills and professions, reputation, quest log, equipped gear with durability, every bag (with the bag names) and the bank (open the bank once to save it). Each item includes its vendor price, its TSM market value when TradeSkillMaster is installed, and the Sell or List verdict when that addon is installed.

On login it creates an **Update Site** macro (`/invreport`). Put it on a bar and press it whenever you want your website current.

## Install

Download `InventoryReporter.zip` from the latest release, unzip it into `World of Warcraft\_forever_\Interface\AddOns`, restart WoW, and make sure "Inventory Reporter" is ticked in the AddOns list.

To show the data on a website of your own, follow "Get your own character site" on the addons page.
