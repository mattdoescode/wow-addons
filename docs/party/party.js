import { escapeHtml, formatCopper, getArray, getNumber, getBagItems, renderItemIcon, fillMissingItemIcons, loadPartyData } from "../shared.js";

const partyTabs = [["overview", "Overview"], ["quests", "Shared quests"], ["items", "Item search"], ["gear", "Gear compare"]];
const equipmentSlotOrder = ["Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger 1", "Finger 2", "Trinket 1", "Trinket 2", "Main Hand", "Off Hand", "Ranged"];
const compareStats = [["strength", "Strength"], ["agility", "Agility"], ["stamina", "Stamina"], ["intellect", "Intellect"], ["spirit", "Spirit"], ["armor", "Armor"]];
const partyState = { characters: [], activeTab: "overview", questFilter: false, itemQuery: "", selectedKeys: [], hasInitializedCompare: false, searchTimer: 0 };
const partyTabsElement = document.querySelector("#partyTabs");
const partyContentElement = document.querySelector("#partyContent");

function getIdentity(characterEntry) {
  return characterEntry.record.identity ?? {};
}

function getCharacterLabel(characterEntry) {
  const identity = getIdentity(characterEntry);
  return `${identity.name ?? characterEntry.key} (${characterEntry.player})`;
}

function renderTabs() {
  partyTabsElement.innerHTML = partyTabs.map(([tabId, label]) => `<button class="tab-button${partyState.activeTab === tabId ? " active" : ""}" data-tab="${tabId}" aria-pressed="${partyState.activeTab === tabId}">${label}</button>`).join("");
  partyTabsElement.querySelectorAll("button").forEach((button) => button.addEventListener("click", () => {
    partyState.activeTab = button.dataset.tab;
    window.location.hash = partyState.activeTab;
    renderPage();
  }));
}

function renderOverview() {
  const cards = partyState.characters.map((characterEntry) => {
    const identity = getIdentity(characterEntry);
    const record = characterEntry.record;
    const location = record.location?.zone ?? "Location unknown";
    const savedAt = record.savedAt ?? "Update time unavailable";
    return `<article class="party-card"><div class="party-card-top"><span class="party-player">${escapeHtml(characterEntry.player)}</span><span class="muted">Level ${escapeHtml(identity.level ?? "?")}</span></div><h2><a href="../?character=${encodeURIComponent(characterEntry.key)}">${escapeHtml(identity.name ?? characterEntry.key)}</a></h2><p class="party-subtitle">${escapeHtml(identity.race ?? "Unknown race")} ${escapeHtml(identity.class ?? "Adventurer")}</p><div class="party-card-details"><span>${escapeHtml(location)}</span><strong>${formatCopper(record.money ?? record.moneyInCopper ?? 0)}</strong></div><small class="muted">Updated ${escapeHtml(savedAt)}</small></article>`;
  }).join("");
  partyContentElement.innerHTML = `<div class="party-card-grid">${cards}</div>`;
}

function getQuestKey(quest) {
  if (quest.id !== undefined && quest.id !== null && quest.id !== "") return `id:${quest.id}`;
  return `title:${String(quest.title ?? "").trim().toLowerCase()}`;
}

function getQuestGroups() {
  const questsByKey = new Map();
  partyState.characters.forEach((characterEntry) => {
    let currentZone = "Unknown zone";
    getArray(characterEntry.record.quests).forEach((quest) => {
      if (quest.isHeader) {
        currentZone = quest.title ?? currentZone;
        return;
      }
      const questKey = getQuestKey(quest);
      if (!questsByKey.has(questKey)) questsByKey.set(questKey, { quest, zone: quest.zone ?? currentZone, holders: [] });
      const group = questsByKey.get(questKey);
      group.holders.push({ characterEntry, quest });
      if (quest.zone) group.zone = quest.zone;
    });
  });
  return [...questsByKey.values()].map((group) => {
    const holderKeys = new Set(group.holders.map(({ characterEntry }) => characterEntry.key));
    const completedKeys = new Set();
    partyState.characters.forEach((characterEntry) => {
      const completedQuests = getArray(characterEntry.record.completedQuests);
      if (completedQuests.some((completedQuest) => getQuestKey(completedQuest) === getQuestKey(group.quest))) completedKeys.add(characterEntry.key);
    });
    const canJoin = partyState.characters.filter((characterEntry) => !holderKeys.has(characterEntry.key) && !completedKeys.has(characterEntry.key));
    return { ...group, canJoin, participationCount: group.holders.length + canJoin.length };
  }).filter((group) => !partyState.questFilter || group.holders.length >= 2);
}

function renderQuestHolder(holder) {
  const identity = getIdentity(holder.characterEntry);
  const objectives = getArray(holder.quest.objectives).map((objective) => `<li class="${objective.isFinished ? "complete" : "muted"}">${escapeHtml(objective.text ?? "")}</li>`).join("");
  const readyText = holder.quest.isComplete ? `<span class="complete">Ready to turn in</span>` : "";
  return `<article class="quest-member"><div class="quest-member-heading"><strong>${escapeHtml(getCharacterLabel(holder.characterEntry))}</strong><span class="muted">Level ${escapeHtml(identity.level ?? "?")}</span>${readyText}</div>${objectives ? `<ul class="quest-objectives">${objectives}</ul>` : ""}</article>`;
}

function renderCanJoin(characterEntry, questLevel) {
  const identity = getIdentity(characterEntry);
  const level = getNumber(identity.level);
  const levelWarning = level && questLevel && level <= questLevel - 5 ? " level-warning" : "";
  return `<span class="member-chip${levelWarning}">${escapeHtml(getCharacterLabel(characterEntry))} <small>Level ${escapeHtml(identity.level ?? "?")}</small></span>`;
}

function renderQuestCard(group) {
  const quest = group.quest;
  const questLevel = getNumber(quest.level);
  const link = quest.id ? `<a href="https://www.wowhead.com/classic/quest=${encodeURIComponent(quest.id)}" target="_blank" rel="noopener">${escapeHtml(quest.title ?? `Quest ${quest.id}`)}</a>` : escapeHtml(quest.title ?? "Untitled quest");
  const holders = group.holders.map(renderQuestHolder).join("");
  const joiners = group.canJoin.map((characterEntry) => renderCanJoin(characterEntry, questLevel)).join("");
  return `<article class="shared-quest"><div class="shared-quest-title"><h3>${link}</h3><span class="muted">Level ${escapeHtml(quest.level ?? "?")}</span></div><p class="muted">${escapeHtml(group.zone)}</p><div class="shared-quest-columns"><section><h4>On it</h4>${holders || `<span class="muted">No one</span>`}</section><section><h4>Can join</h4><div class="member-chips">${joiners || `<span class="muted">No one</span>`}</div></section></div></article>`;
}

function renderQuests() {
  const quests = getQuestGroups();
  const zones = new Map();
  quests.forEach((group) => {
    if (!zones.has(group.zone)) zones.set(group.zone, []);
    zones.get(group.zone).push(group);
  });
  const sortedZones = [...zones.entries()].sort(([firstZone], [secondZone]) => firstZone.localeCompare(secondZone));
  const groupsMarkup = sortedZones.map(([zone, zoneQuests]) => {
    zoneQuests.sort((firstQuest, secondQuest) => secondQuest.participationCount - firstQuest.participationCount || String(firstQuest.quest.title ?? "").localeCompare(String(secondQuest.quest.title ?? "")));
    return `<section class="quest-zone"><h2 class="section-title">${escapeHtml(zone)}</h2><div class="quest-list">${zoneQuests.map(renderQuestCard).join("")}</div></section>`;
  }).join("");
  partyContentElement.innerHTML = `<div class="tab-toolbar"><label class="check-control"><input id="sharedQuestFilter" type="checkbox"${partyState.questFilter ? " checked" : ""}> Only quests 2+ of you have</label></div>${groupsMarkup || `<div class="empty-state">No matching quests found.</div>`}`;
  document.querySelector("#sharedQuestFilter").addEventListener("change", (event) => {
    partyState.questFilter = event.target.checked;
    renderQuests();
  });
}

function collectItems() {
  const itemsByKey = new Map();
  partyState.characters.forEach((characterEntry) => {
    const record = characterEntry.record;
    const locations = [
      ["bags", getBagItems(record.bags)],
      ["bank", getBagItems(record.bank?.bags)],
      ["equipped", getArray(record.equipment)],
    ];
    locations.forEach(([location, items]) => items.forEach((item) => {
      const itemKey = item.id ? `id:${item.id}` : `name:${String(item.name ?? "").toLowerCase()}`;
      if (!itemsByKey.has(itemKey)) itemsByKey.set(itemKey, { item, holders: new Map() });
      const aggregate = itemsByKey.get(itemKey);
      if (!aggregate.holders.has(characterEntry.key)) aggregate.holders.set(characterEntry.key, { characterEntry, bags: 0, bank: 0, equipped: false });
      const holder = aggregate.holders.get(characterEntry.key);
      if (location === "equipped") holder.equipped = true;
      if (location === "bags") holder.bags += getNumber(item.count) || 1;
      if (location === "bank") holder.bank += getNumber(item.count) || 1;
    }));
  });
  return [...itemsByKey.values()];
}

function renderItemHolder(holder) {
  const locations = [];
  if (holder.bags) locations.push(`bags x${holder.bags}`);
  if (holder.bank) locations.push(`bank x${holder.bank}`);
  if (holder.equipped) locations.push("equipped");
  return `<li>${escapeHtml(getCharacterLabel(holder.characterEntry))} - ${locations.join(" / ")}</li>`;
}

function renderItemSearchResults() {
  const normalizedQuery = partyState.itemQuery.trim().toLowerCase();
  const matchingItems = collectItems().filter(({ item, holders }) => {
    if (!normalizedQuery && holders.size < 2) return false;
    return !normalizedQuery || String(item.name ?? "").toLowerCase().includes(normalizedQuery);
  }).sort((firstItem, secondItem) => String(firstItem.item.name ?? "").localeCompare(String(secondItem.item.name ?? "")));
  const visibleItems = matchingItems.slice(0, 200);
  const rows = visibleItems.map(({ item, holders }) => {
    const quality = Math.min(5, Math.max(0, Math.floor(getNumber(item.quality))));
    const itemLink = item.id ? `https://www.wowhead.com/classic/item=${encodeURIComponent(item.id)}` : "#";
    return `<article class="party-item-row">${renderItemIcon(item, quality)}<div class="party-item-main"><strong class="quality-${quality}"><a href="${itemLink}" target="_blank" rel="noopener">${escapeHtml(item.name ?? `Item ${item.id ?? "?"}`)}</a></strong><ul>${[...holders.values()].map(renderItemHolder).join("")}</ul></div></article>`;
  }).join("");
  const resultNote = matchingItems.length > 200 ? `<p class="muted">Showing the first 200 results. Add a search term to narrow the list.</p>` : "";
  const emptyLabel = normalizedQuery ? "No matching items found." : "No items are shared by two or more characters.";
  partyContentElement.innerHTML = `<div class="party-search"><label class="muted" for="partyItemSearch">Search items</label><input id="partyItemSearch" type="search" placeholder="Search item names" value="${escapeHtml(partyState.itemQuery)}"><span class="muted">${normalizedQuery ? "Search across bags, bank, and equipped gear" : "Items 2+ of you carry"}</span></div><div class="party-item-list">${rows || `<div class="empty-state">${emptyLabel}</div>`}</div>${resultNote}`;
  document.querySelector("#partyItemSearch").addEventListener("input", (event) => {
    partyState.itemQuery = event.target.value;
    window.clearTimeout(partyState.searchTimer);
    partyState.searchTimer = window.setTimeout(renderItemSearchResults, 180);
  });
  fillMissingItemIcons(partyContentElement);
}

function getSelectedCharacters() {
  return partyState.characters.filter((characterEntry) => partyState.selectedKeys.includes(characterEntry.key));
}

function getEquipmentBySlot(characterEntry) {
  return new Map(getArray(characterEntry.record.equipment).map((item) => [item.slot, item]));
}

function renderGearCell(item, bestQuality) {
  if (!item) return `<td><span class="muted">Empty</span></td>`;
  const quality = getNumber(item.quality);
  const behindClass = bestQuality - quality >= 2 ? " gear-behind" : "";
  const link = item.id ? `https://www.wowhead.com/classic/item=${encodeURIComponent(item.id)}` : "#";
  return `<td class="${behindClass.trim()}"><div class="gear-cell">${renderItemIcon(item, quality)}<a class="quality-${Math.min(5, Math.max(0, Math.floor(quality)))}" href="${link}" target="_blank" rel="noopener">${escapeHtml(item.name ?? `Item ${item.id ?? "?"}`)}</a></div></td>`;
}

function renderGearRows(selectedCharacters) {
  const equipmentByCharacter = selectedCharacters.map(getEquipmentBySlot);
  const presentSlots = new Set(equipmentByCharacter.flatMap((equipment) => [...equipment.keys()]));
  const orderedSlots = [...equipmentSlotOrder, ...[...presentSlots].filter((slot) => !equipmentSlotOrder.includes(slot)).sort((firstSlot, secondSlot) => firstSlot.localeCompare(secondSlot))];
  const identityRows = [
    ["Level", selectedCharacters.map((characterEntry) => escapeHtml(getIdentity(characterEntry).level ?? "?"))],
    ["Class", selectedCharacters.map((characterEntry) => escapeHtml(getIdentity(characterEntry).class ?? "Unknown"))],
  ];
  const statRows = compareStats.filter(([statKey]) => selectedCharacters.some((characterEntry) => characterEntry.record.stats?.[statKey] !== undefined)).map(([statKey, statLabel]) => [statLabel, selectedCharacters.map((characterEntry) => {
    const statValue = characterEntry.record.stats?.[statKey];
    return statValue === undefined || statValue === null ? "<span class=\"muted\">Unavailable</span>" : escapeHtml(statValue);
  })]);
  const extraRows = [...identityRows, ...statRows].map(([rowLabel, values]) => `<tr><th scope="row">${rowLabel}</th>${values.map((value) => `<td>${value}</td>`).join("")}</tr>`).join("");
  const gearRows = orderedSlots.map((slot) => {
    const items = equipmentByCharacter.map((equipment) => equipment.get(slot));
    const bestQuality = Math.max(0, ...items.filter(Boolean).map((item) => getNumber(item.quality)));
    return `<tr><th scope="row">${escapeHtml(slot)}</th>${items.map((item) => renderGearCell(item, bestQuality)).join("")}</tr>`;
  }).join("");
  return `${extraRows}${gearRows}`;
}

function renderGearCompare() {
  const characterCheckboxes = partyState.characters.map((characterEntry) => `<label class="check-control"><input type="checkbox" data-character-key="${escapeHtml(characterEntry.key)}"${partyState.selectedKeys.includes(characterEntry.key) ? " checked" : ""}> ${escapeHtml(getCharacterLabel(characterEntry))}</label>`).join("");
  const selectedCharacters = getSelectedCharacters();
  const columnHeaders = selectedCharacters.map((characterEntry) => `<th scope="col">${escapeHtml(getCharacterLabel(characterEntry))}</th>`).join("");
  const tableMarkup = selectedCharacters.length ? `<div class="compare-table-scroll"><table class="compare-table"><thead><tr><th scope="col">Slot</th>${columnHeaders}</tr></thead><tbody>${renderGearRows(selectedCharacters)}</tbody></table></div>` : `<div class="empty-state">Select at least one character to compare.</div>`;
  partyContentElement.innerHTML = `<div class="gear-controls"><span class="muted">Choose characters</span><div class="gear-character-options">${characterCheckboxes}</div></div>${tableMarkup}`;
  partyContentElement.querySelectorAll("input[data-character-key]").forEach((checkbox) => checkbox.addEventListener("change", () => {
    if (checkbox.checked) partyState.selectedKeys.push(checkbox.dataset.characterKey);
    if (!checkbox.checked) partyState.selectedKeys = partyState.selectedKeys.filter((key) => key !== checkbox.dataset.characterKey);
    renderGearCompare();
  }));
  fillMissingItemIcons(partyContentElement);
}

function renderActiveTab() {
  if (partyState.activeTab === "quests") return renderQuests();
  if (partyState.activeTab === "items") return renderItemSearchResults();
  if (partyState.activeTab === "gear") return renderGearCompare();
  return renderOverview();
}

function renderPage() {
  renderTabs();
  renderActiveTab();
}

async function loadParty() {
  const isSampleParty = new URLSearchParams(window.location.search).get("sample") === "1";
  const dataBase = isSampleParty ? "../sample-party" : "../data";
  try {
    partyState.characters = await loadPartyData(dataBase);
    if (!partyState.hasInitializedCompare) {
      partyState.selectedKeys = partyState.characters.slice(0, 2).map((characterEntry) => characterEntry.key);
      partyState.hasInitializedCompare = true;
    }
    const requestedTab = window.location.hash.slice(1);
    partyState.activeTab = partyTabs.some(([tabId]) => tabId === requestedTab) ? requestedTab : "overview";
    document.querySelector("#partyUpdatedAt").textContent = `${partyState.characters.length} characters`;
    document.querySelector("#partyRefresh").textContent = `Refreshed ${new Date().toLocaleTimeString()}`;
    renderPage();
  } catch (error) {
    partyContentElement.innerHTML = `<div class="empty-state">${escapeHtml(error.message)}</div>`;
  }
}

window.addEventListener("hashchange", () => {
  const requestedTab = window.location.hash.slice(1);
  if (!partyTabs.some(([tabId]) => tabId === requestedTab)) return;
  partyState.activeTab = requestedTab;
  renderPage();
});

loadParty();
window.setInterval(loadParty, 60000);
