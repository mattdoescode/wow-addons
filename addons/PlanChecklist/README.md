---
title: Plan Checklist
summary: A small on-screen list of your next plan steps. Each step checks itself (skill, recipe, bag contents, quest log, action bar) and disappears the moment it is done, so you never have to verify anything.
command: /plan | Show or hide the list
command: /plan reset | Move the list back to the right side and clear steps you marked done by hand
---

# Plan Checklist

The list shows your next six open steps in order, with the next one marked. Left-click a step to set a waypoint to it (or run its command, like abandoning a quest). Right-click a step to mark it done by hand; only steps the game can't detect, like picking up a flight path, need that. Drag the list to move it.

When a step completes, chat says "done:" and names the next step.

The steps live in `PlanSteps.lua`.
