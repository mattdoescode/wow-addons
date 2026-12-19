---
title: Quest Cleanup
summary: Abandons a planned list of low-XP, out-of-the-way quests with one command.
command: /questdrop | List which of the planned quests are still in your log, and why each is worth dropping
command: /questdrop apply | Abandon all of them
---

# Quest Cleanup

`/questdrop` lists the quests from the list that are still in your log with the reason each one is not worth the trip. `/questdrop apply` abandons them and prints each one as it goes. Abandoned quests can usually be picked up again from the same quest giver.

The list lives in `LOW_VALUE_QUESTS` at the top of `QuestCleanup.lua`, by quest ID.
