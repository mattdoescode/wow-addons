---
title: Hotbar Setup
summary: One command puts every rogue ability you know on your action bars in a planned layout, including the stealth bar.
command: /hotbar show | List the layout without changing anything
command: /hotbar add Pick Lock | Put any spell you know in the first empty slot of the right-side bars
command: /hotbar apply | Put it on your bars and bind Shift + 1 to = to the bottom left bar
---

# Hotbar Setup

`/hotbar apply` fills three bars:

- **Bar 1 (1 to =):** Sinister Strike, Eviscerate, Slice and Dice, Kick, Backstab, Shank, Evasion, Sprint, Riposte (or Throw), Blade Flurry (or Feint), Expose Armor, Stealth.
- **Bar 1 while stealthed (1 to =):** Cheap Shot, Ambush, Sap, Pick Pocket, Distract, Sinister Strike, Evasion, Sprint, Throw, Garrote, Stealth.
- **Bottom left bar (Shift + 1 to =):** Vanish, Stoneform, your best bandage, your best healing potion, Gouge, Kidney Shot, Find Minerals, Hearthstone.

That is the layout with a dagger in your main hand. With any other weapon, Shank is on 5, Kidney Shot on 6, Rupture on Shift + 6 and Garrote on 2 in stealth. Run `/hotbar apply` again after changing weapon type.

Where two abilities share a slot, the first one you know is used. Pick Lock is not in the layout; `/hotbar add Pick Lock` puts it on a right-side bar.

Abilities you have not learned and items you do not carry are skipped and listed in chat, and those slots keep what they had. Run it again after training to fill them in. It refuses to run in combat.

Shift + 1 to = are rebound to the bottom left bar, replacing the default action page keys. Turn on Action Bar 2 in Options if that bar is hidden.
