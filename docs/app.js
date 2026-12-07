const tabDefinitions = [
  ["inventory", "Inventory"],
  ["gear", "Gear"],
  ["stats", "Stats"],
  ["talents", "Talents"],
  ["skills", "Professions / Skills"],
  ["reputation", "Reputation"],
  ["quests", "Quests"],
  ["debug", "Debug"],
];
const classColors = { Warrior: "#c69b6d", Paladin: "#f48cba", Hunter: "#aad372", Rogue: "#fff468", Priest: "#ffffff", Shaman: "#0070dd", Mage: "#3fc7eb", Warlock: "#8788ee", Druid: "#ff7c0a" };
const pageState = { data: {}, characters: {}, characterKey: "", activeTab: "inventory", sortBy: "value", filterText: "", groupIdentical: false };
const characterControls = document.querySelector("#characterControls");
const characterHeader = document.querySelector("#characterHeader");
const summaryCards = document.querySelector("#summaryCards");
const tabNavigation = document.querySelector("#tabNavigation");
const tabContent = document.querySelector("#tabContent");
const ICON_BASE_URL = "https://wow.zamimg.com/images/wow/icons/large/";
const FALLBACK_ICON_NAME = "inv_misc_questionmark";
const ICON_CACHE_KEY = "inventoryReporterIconNames";
const iconNamesByItemId = JSON.parse(localStorage.getItem(ICON_CACHE_KEY) || "{}");
const pendingIconLookups = new Map();
const QUEST_NAME_CACHE_KEY = "inventoryReporterQuestNames";
const questNamesById = JSON.parse(localStorage.getItem(QUEST_NAME_CACHE_KEY) || "{}");
const pendingQuestNameLookups = new Map();

function escapeHtml(value) {
  return String(value ?? "").replace(/[&<>"']/g, (character) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[character]);
}

function getCharacter() {
  return pageState.characters[pageState.characterKey] ?? {};
}

function getIdentity() {
  return getCharacter().identity ?? {};
}

function getArray(value) {
  if (Array.isArray(value)) return value;
  if (value && typeof value === "object") return Object.values(value);
  return [];
}

function getNumber(value) {
  const parsedValue = Number(value);
  return Number.isFinite(parsedValue) ? parsedValue : 0;
}

function formatCopper(copperAmount) {
  const safeCopper = Math.max(0, Math.floor(getNumber(copperAmount)));
  const goldAmount = Math.floor(safeCopper / 10000);
  const silverAmount = Math.floor((safeCopper % 10000) / 100);
  const copperRemainder = safeCopper % 100;
  return `<span class="gold">${goldAmount}g</span> <span class="silver">${silverAmount}s</span> <span class="copper">${copperRemainder}c</span>`;
}

function formatDuration(seconds) {
  const totalMinutes = Math.floor(getNumber(seconds) / 60);
  const days = Math.floor(totalMinutes / 1440);
  const hours = Math.floor((totalMinutes % 1440) / 60);
  const minutes = totalMinutes % 60;
  const parts = [];
  if (days) parts.push(`${days}d`);
  if (hours || days) parts.push(`${hours}h`);
  parts.push(`${minutes}m`);
  return parts.join(" ");
}

function getItemMarketValue(item) {
  return getNumber(item.marketValueInCopper) * Math.max(1, getNumber(item.count) || 1);
}

function getItemVendorValue(item) {
  return getNumber(item.vendorPriceInCopper) * Math.max(1, getNumber(item.count) || 1);
}

function getBagItems(bags) {
  return getArray(bags).flatMap((bag) => getArray(bag.items));
}

function getAllItems(character) {
  const bagItems = getBagItems(character.bags);
  const bankItems = getBagItems(character.bank?.bags);
  return [...bagItems, ...bankItems, ...getArray(character.equipment)];
}

function renderSummary() {
  const character = getCharacter();
  const bagItems = getBagItems(character.bags);
  const bankItems = getBagItems(character.bank?.bags);
  const allItems = getAllItems(character);
  const auctionItems = allItems.filter((item) => item.verdict === "auction");
  const cards = [
    ["Bag market value", bagItems.reduce((total, item) => total + getItemMarketValue(item), 0), `${bagItems.length} item stacks`],
    ["Bank market value", bankItems.reduce((total, item) => total + getItemMarketValue(item), 0), `${bankItems.length} item stacks`],
    ["Vendor value", allItems.reduce((total, item) => total + getItemVendorValue(item), 0), "Everything carried, banked, and equipped"],
    ["List on AH", auctionItems.reduce((total, item) => total + getItemMarketValue(item), 0), `${auctionItems.length} item stacks flagged`],
  ];
  summaryCards.innerHTML = cards.map(([label, copper, note]) => `<article class="summary-card"><span class="summary-label">${label}</span><strong class="summary-value">${formatCopper(copper)}</strong><span class="summary-note">${note}</span></article>`).join("");
}

function formatUpdatedAt(character) {
  const epoch = getNumber(character.savedAtEpoch);
  const savedDate = epoch ? new Date(epoch * 1000) : new Date(String(character.savedAt ?? "").replace(" ", "T"));
  if (Number.isNaN(savedDate.getTime())) return "Updated time unavailable";
  const minutesAgo = Math.max(0, Math.floor((Date.now() - savedDate.getTime()) / 60000));
  if (minutesAgo < 1) return "Updated just now";
  return `Updated ${minutesAgo} minute${minutesAgo === 1 ? "" : "s"} ago`;
}

function renderHeader() {
  const character = getCharacter();
  const identity = getIdentity();
  const className = identity.class ?? "Adventurer";
  const classColor = classColors[className] ?? "#e8edf3";
  const factionClass = String(identity.faction ?? "").toLowerCase() === "horde" ? "horde" : "alliance";
  const guildText = identity.guild ? ` · ${escapeHtml(identity.guild)}${identity.guildRank ? `, ${escapeHtml(identity.guildRank)}` : ""}` : "";
  const placeText = [character.location?.zone, character.location?.subZone].filter(Boolean).map(escapeHtml).join(" · ");
  const money = character.money ?? character.moneyInCopper;
  characterHeader.innerHTML = `<div class="character-title"><h1>${escapeHtml(identity.name ?? pageState.characterKey ?? "Unknown")}</h1><span style="color:${classColor};font-weight:750">Level ${escapeHtml(identity.level ?? "?")} ${escapeHtml(identity.race ?? "")} ${escapeHtml(className)}</span></div><div class="identity-line"><span class="faction ${factionClass}">${escapeHtml(identity.faction ?? "Faction unknown")}</span>${identity.guild ? `<span>${guildText.slice(3)}</span>` : ""}${placeText ? `<span>${placeText}</span>` : ""}${money !== undefined ? `<span>${formatCopper(money)}</span>` : ""}</div>`;
  const played = character.played ?? {};
  const xp = getNumber(identity.xp);
  const xpMaximum = getNumber(identity.xpMax);
  const restedXp = getNumber(identity.restedXp);
  const xpPercent = xpMaximum > 0 ? Math.min(100, (xp / xpMaximum) * 100) : 0;
  const restedPercent = xpMaximum > 0 ? Math.min(100 - xpPercent, (restedXp / xpMaximum) * 100) : 0;
  const xpMarkup = xpMaximum > 0 ? `<div class="xp-copy"><span>XP ${xp.toLocaleString()} / ${xpMaximum.toLocaleString()}${restedXp ? ` · ${restedXp.toLocaleString()} rested` : ""}</span><span>${Math.floor(xpPercent)}%</span></div><div class="progress-track"><span class="progress-fill" style="width:${xpPercent}%"></span><span class="rested-fill" style="left:${xpPercent}%;width:${restedPercent}%"></span></div>` : "";
  const playedMarkup = played.totalSeconds ? `<div class="muted" style="margin-top:10px">Played ${formatDuration(played.totalSeconds)} total${played.levelSeconds ? ` · ${formatDuration(played.levelSeconds)} this level` : ""}</div>` : "";
  document.querySelector("#xpArea").innerHTML = `${xpMarkup}${playedMarkup}`;
  document.querySelector("#updatedAt").textContent = formatUpdatedAt(character);
}

function renderCharacterPicker() {
  const characterEntries = Object.entries(pageState.characters);
  if (characterEntries.length < 2) {
    characterControls.innerHTML = "";
    return;
  }
  const options = characterEntries.map(([characterKey, character]) => `<option value="${escapeHtml(characterKey)}">${escapeHtml(character.identity?.name ?? characterKey)}${character.identity?.realm ? ` · ${escapeHtml(character.identity.realm)}` : ""}</option>`).join("");
  characterControls.innerHTML = `<label class="muted" for="characterPicker">Character</label><br><select id="characterPicker">${options}</select>`;
  const picker = document.querySelector("#characterPicker");
  picker.value = pageState.characterKey;
  picker.addEventListener("change", () => {
    pageState.characterKey = picker.value;
    localStorage.setItem("inventoryReporterCharacter", pageState.characterKey);
    renderPage();
  });
}

function renderTabs() {
  tabNavigation.innerHTML = tabDefinitions.map(([tabId, label]) => `<button class="tab-button${pageState.activeTab === tabId ? " active" : ""}" data-tab="${tabId}" aria-pressed="${pageState.activeTab === tabId}">${label}</button>`).join("");
  tabNavigation.querySelectorAll("button").forEach((button) => button.addEventListener("click", () => {
    pageState.activeTab = button.dataset.tab;
    renderTabs();
    renderTabContent();
  }));
}

function iconUrlFor(iconName) {
  return `${ICON_BASE_URL}${encodeURIComponent(iconName)}.jpg`;
}

function lookUpIconName(itemId) {
  if (pendingIconLookups.has(itemId)) return pendingIconLookups.get(itemId);
  const lookup = fetch(`https://nether.wowhead.com/tooltip/item/${encodeURIComponent(itemId)}?dataEnv=4&locale=0`)
    .then((response) => (response.ok ? response.json() : {}))
    .then((tooltip) => tooltip.icon || FALLBACK_ICON_NAME)
    .catch(() => FALLBACK_ICON_NAME)
    .then((iconName) => {
      iconNamesByItemId[itemId] = iconName;
      localStorage.setItem(ICON_CACHE_KEY, JSON.stringify(iconNamesByItemId));
      return iconName;
    });
  pendingIconLookups.set(itemId, lookup);
  return lookup;
}

function fillMissingItemIcons() {
  tabContent.querySelectorAll("img.item-icon[data-item-id]:not([data-resolved])").forEach((iconImage) => {
    const itemId = iconImage.dataset.itemId;
    lookUpIconName(itemId).then((iconName) => {
      iconImage.src = iconUrlFor(iconName);
      iconImage.dataset.resolved = "true";
    });
  });
}

function lookUpQuestName(questId) {
  if (pendingQuestNameLookups.has(questId)) return pendingQuestNameLookups.get(questId);
  const lookup = fetch(`https://nether.wowhead.com/tooltip/quest/${encodeURIComponent(questId)}?dataEnv=4&locale=0`)
    .then((response) => (response.ok ? response.json() : {}))
    .then((tooltip) => tooltip.name || null)
    .catch(() => null)
    .then((questName) => {
      if (!questName) return null;
      questNamesById[questId] = questName;
      localStorage.setItem(QUEST_NAME_CACHE_KEY, JSON.stringify(questNamesById));
      return questName;
    });
  pendingQuestNameLookups.set(questId, lookup);
  return lookup;
}

function fillMissingQuestNames() {
  tabContent.querySelectorAll("[data-quest-id]:not([data-resolved])").forEach((questLink) => {
    lookUpQuestName(questLink.dataset.questId).then((questName) => {
      questLink.dataset.resolved = "true";
      if (questName) questLink.textContent = questName;
    });
  });
}

function renderItemIcon(item, quality) {
  const knownIconName = item.id ? iconNamesByItemId[item.id] : FALLBACK_ICON_NAME;
  const resolvedAttribute = knownIconName ? " data-resolved=\"true\"" : "";
  const itemIdAttribute = item.id ? ` data-item-id="${escapeHtml(item.id)}"` : "";
  return `<img class="item-icon quality-border-${quality}" src="${iconUrlFor(knownIconName || FALLBACK_ICON_NAME)}" alt="" width="36" height="36" loading="lazy"${itemIdAttribute}${resolvedAttribute}>`;
}

function renderEmptySlots(emptySlotCount) {
  if (emptySlotCount <= 0) return "";
  const emptySlots = Array.from({ length: emptySlotCount }, () => '<span class="empty-slot"></span>').join("");
  return `<div class="empty-slot-row" aria-label="${emptySlotCount} empty slots">${emptySlots}</div>`;
}

function renderItem(item) {
  const quality = Math.min(5, Math.max(0, Math.floor(getNumber(item.quality))));
  const count = Math.max(1, getNumber(item.count) || 1);
  const verdict = item.verdict === "auction" ? ["List on AH", "auction"] : item.verdict === "vendor" ? ["Vendor", "vendor"] : ["Unknown", "unknown"];
  const link = item.id ? `https://www.wowhead.com/classic/item=${encodeURIComponent(item.id)}` : "#";
  const name = escapeHtml(item.name ?? `Item ${item.id ?? "?"}`);
  return `<article class="item-card">${renderItemIcon(item, quality)}<div class="item-body"><div class="item-top"><span class="item-name quality-${quality}"><a href="${link}" target="_blank" rel="noopener">${name}</a></span><span class="item-count">×${count}</span></div><div class="item-values"><span>Market ${formatCopper(getItemMarketValue(item))}</span><span>Vendor ${formatCopper(getItemVendorValue(item))}</span></div><span class="verdict verdict-${verdict[1]}">${verdict[0]}</span></div></article>`;
}

function groupItems(items) {
  const groupedItems = new Map();
  items.forEach((item) => {
    const groupKey = `${item.id ?? ""}:${item.name ?? ""}:${item.quality ?? ""}:${item.verdict ?? ""}`;
    const existingItem = groupedItems.get(groupKey);
    if (!existingItem) {
      groupedItems.set(groupKey, { ...item });
      return;
    }
    existingItem.count = getNumber(existingItem.count) + getNumber(item.count || 1);
  });
  return [...groupedItems.values()];
}

function sortAndFilterItems(items) {
  const filteredItems = items.filter((item) => String(item.name ?? "").toLowerCase().includes(pageState.filterText.toLowerCase()));
  const visibleItems = pageState.groupIdentical ? groupItems(filteredItems) : [...filteredItems];
  visibleItems.sort((firstItem, secondItem) => {
    if (pageState.sortBy === "name") return String(firstItem.name ?? "").localeCompare(String(secondItem.name ?? ""));
    if (pageState.sortBy === "quality") return getNumber(secondItem.quality) - getNumber(firstItem.quality) || String(firstItem.name ?? "").localeCompare(String(secondItem.name ?? ""));
    return getItemMarketValue(secondItem) - getItemMarketValue(firstItem);
  });
  return visibleItems;
}

function describeContainerName(container, position) {
  if (container.name) return container.name;
  if (Number(container.index) === 0) return "Backpack";
  if (Number(container.index) < 0) return "Bank slots";
  return container.index === undefined ? `Bag ${position + 1}` : `Bag ${Number(container.index) + 1}`;
}

function renderContainerChip(container, position) {
  const quality = Math.min(5, Math.max(0, Math.floor(getNumber(container.quality ?? 1))));
  const name = escapeHtml(describeContainerName(container, position));
  const linkedName = container.id ? `<a href="https://www.wowhead.com/classic/item=${encodeURIComponent(container.id)}" target="_blank" rel="noopener">${name}</a>` : name;
  const slotUsage = container.freeSlots === undefined ? `${escapeHtml(container.slots ?? "?")} slots` : `${getNumber(container.slots) - getNumber(container.freeSlots)} / ${escapeHtml(container.slots)} used`;
  return `<div class="container-chip"><span class="item-name quality-${quality}">${linkedName}</span><small>${slotUsage}</small></div>`;
}

function renderStorageSection(title, containers, unavailableText) {
  if (!containers.length) return `<h2 class="section-title">${title}</h2><div class="empty-state">${unavailableText}</div>`;
  const totalSlots = containers.reduce((total, container) => total + getNumber(container.slots), 0);
  const freeSlots = containers.reduce((total, container) => total + getNumber(container.freeSlots), 0);
  const cards = sortAndFilterItems(getBagItems(containers));
  const itemGrid = cards.length ? `<div class="item-grid">${cards.map(renderItem).join("")}</div>` : `<div class="empty-state">No matching items</div>`;
  const isShowingEverySlot = !pageState.filterText && !pageState.groupIdentical;
  const emptySlots = isShowingEverySlot ? renderEmptySlots(freeSlots) : "";
  return `<h2 class="section-title">${title} <small class="muted">${totalSlots - freeSlots} / ${totalSlots} slots used, ${freeSlots} free</small></h2><div class="container-row">${containers.map(renderContainerChip).join("")}</div><section class="bag-section">${itemGrid}${emptySlots}</section>`;
}

function renderInventory() {
  const character = getCharacter();
  const bags = getArray(character.bags);
  const bankBags = getArray(character.bank?.bags);
  const filterValue = escapeHtml(pageState.filterText);
  const toolbar = `<div class="tab-toolbar"><div class="control-group"><label class="muted" for="itemFilter">Filter</label><input id="itemFilter" type="search" placeholder="Search items" value="${filterValue}"><label class="muted" for="itemSort">Sort</label><select id="itemSort"><option value="value">Market value</option><option value="name">Name</option><option value="quality">Quality</option></select></div><label class="check-control"><input id="groupItems" type="checkbox"${pageState.groupIdentical ? " checked" : ""}> Group identical items</label></div>`;
  const bagSection = renderStorageSection("Bags", bags, "Bag data is unavailable");
  const bankSection = renderStorageSection("Bank", bankBags, "Open your bank in game once to save it");
  tabContent.innerHTML = `${toolbar}${bagSection}${bankSection}`;
  document.querySelector("#itemFilter").addEventListener("input", (event) => {
    pageState.filterText = event.target.value;
    renderTabContent();
    const newFilter = document.querySelector("#itemFilter");
    newFilter.focus();
    newFilter.setSelectionRange(newFilter.value.length, newFilter.value.length);
  });
  const sortPicker = document.querySelector("#itemSort");
  sortPicker.value = pageState.sortBy;
  sortPicker.addEventListener("change", () => {
    pageState.sortBy = sortPicker.value;
    renderTabContent();
  });
  document.querySelector("#groupItems").addEventListener("change", (event) => {
    pageState.groupIdentical = event.target.checked;
    renderTabContent();
  });
}

function renderGear() {
  const equipment = getArray(getCharacter().equipment);
  if (!equipment.length) {
    tabContent.innerHTML = `<div class="empty-state">Equipment data is unavailable</div>`;
    return;
  }
  const rows = equipment.map((item) => {
    const durabilityMaximum = getNumber(item.durabilityMax);
    const durability = getNumber(item.durability);
    const durabilityPercent = durabilityMaximum > 0 ? Math.min(100, (durability / durabilityMaximum) * 100) : 0;
    const durabilityMarkup = durabilityMaximum ? `<div class="durability"><span class="${durabilityPercent < 25 ? "low" : ""}" style="width:${durabilityPercent}%"></span></div><div class="data-row-detail">Durability ${durability} / ${durabilityMaximum}</div>` : "";
    return `<article class="data-row"><div class="data-row-main"><div class="data-row-title">${escapeHtml(item.slot ?? "Equipment")} · ${escapeHtml(item.name ?? "Unknown item")}</div><div class="data-row-detail">${escapeHtml(item.type ?? "")} ${escapeHtml(item.subType ?? "")}</div>${durabilityMarkup}</div>${renderItem(item)}</article>`;
  }).join("");
  tabContent.innerHTML = `<h2 class="section-title">Equipment</h2><div class="data-list">${rows}</div>`;
}

function renderStats() {
  const stats = getCharacter().stats ?? {};
  const labels = { health: "Health", healthMax: "Maximum health", powerType: "Power type", power: "Power", powerMax: "Maximum power", strength: "Strength", agility: "Agility", stamina: "Stamina", intellect: "Intellect", spirit: "Spirit", armor: "Armor", attackPower: "Attack power", rangedAttackPower: "Ranged attack power", critChance: "Melee critical", rangedCritChance: "Ranged critical", spellCritChance: "Spell critical", dodgeChance: "Dodge", parryChance: "Parry", blockChance: "Block" };
  const cells = Object.entries(labels).filter(([key]) => stats[key] !== undefined).map(([key, label]) => `<div class="stat-cell"><span>${label}</span><strong>${escapeHtml(stats[key])}${key.toLowerCase().includes("chance") ? "%" : ""}</strong></div>`);
  Object.entries(stats.resistances ?? {}).forEach(([school, value]) => cells.push(`<div class="stat-cell"><span>${escapeHtml(school)} resistance</span><strong>${escapeHtml(value)}</strong></div>`));
  tabContent.innerHTML = cells.length ? `<h2 class="section-title">Character stats</h2><div class="stat-grid">${cells.join("")}</div>` : `<div class="empty-state">Stat data is unavailable</div>`;
}

function renderTalents() {
  const talents = getArray(getCharacter().talents);
  if (!talents.length) {
    tabContent.innerHTML = `<div class="empty-state">Talent data is unavailable</div>`;
    return;
  }
  tabContent.innerHTML = `<h2 class="section-title">Talents</h2><div class="data-list">${talents.map((tree) => `<article class="data-row"><div class="data-row-main"><div class="data-row-title">${escapeHtml(tree.name ?? "Talent tree")}</div><div class="data-row-detail">${escapeHtml(tree.pointsSpent ?? 0)} points spent</div><div class="data-row-detail">${getArray(tree.talents).map((talent) => `${escapeHtml(talent.name)} ${escapeHtml(talent.rank ?? 0)}/${escapeHtml(talent.maxRank ?? "?")}`).join(" · ")}</div></div></article>`).join("")}</div>`;
}

function renderSkills() {
  const skills = getArray(getCharacter().skills);
  if (!skills.length) {
    tabContent.innerHTML = `<div class="empty-state">Profession and skill data is unavailable</div>`;
    return;
  }
  tabContent.innerHTML = `<h2 class="section-title">Professions and skills</h2><div class="data-list">${skills.map((skill) => `<article class="data-row${skill.isHeader ? " header-row" : ""}"><div class="data-row-title">${escapeHtml(skill.name ?? "Unknown skill")}</div><span>${skill.isHeader ? "" : `${escapeHtml(skill.rank ?? 0)} / ${escapeHtml(skill.maxRank ?? "?")}`}</span></article>`).join("")}</div>`;
}

function renderReputation() {
  const reputations = getArray(getCharacter().reputations);
  if (!reputations.length) {
    tabContent.innerHTML = `<div class="empty-state">Reputation data is unavailable</div>`;
    return;
  }
  const rows = reputations.map((reputation) => {
    const minimum = getNumber(reputation.min);
    const maximum = getNumber(reputation.max);
    const current = getNumber(reputation.value);
    const progress = maximum > minimum ? Math.min(100, Math.max(0, ((current - minimum) / (maximum - minimum)) * 100)) : 0;
    if (reputation.isHeader) return `<h3 class="section-title">${escapeHtml(reputation.name)}</h3>`;
    return `<div class="reputation-row"><div class="reputation-label"><span>${escapeHtml(reputation.name ?? "Unknown faction")} · ${escapeHtml(reputation.standingLabel ?? "")}</span><span>${current.toLocaleString()} / ${maximum.toLocaleString()}</span></div><div class="reputation-track"><span style="width:${progress}%"></span></div></div>`;
  }).join("");
  tabContent.innerHTML = `<h2 class="section-title">Reputation</h2>${rows}`;
}

function renderQuests() {
  const quests = getArray(getCharacter().quests);
  if (!quests.length) {
    tabContent.innerHTML = `<h2 class="section-title">In progress</h2><div class="empty-state">Quest log is empty</div>${renderCompletedQuests()}`;
    return;
  }
  const questLogMarkup = `<h2 class="section-title">In progress</h2><div class="data-list">${quests.map((quest) => {
    if (quest.isHeader) return `<h3 class="section-title">${escapeHtml(quest.title ?? "Quest group")}</h3>`;
    return renderInProgressQuest(quest);
  }).join("")}</div>`;
  tabContent.innerHTML = questLogMarkup + renderCompletedQuests();
}

function renderInProgressQuest(quest) {
  const title = escapeHtml(quest.title ?? "Untitled quest");
  const titleMarkup = quest.id ? `<a href="https://www.wowhead.com/classic/quest=${encodeURIComponent(quest.id)}" target="_blank" rel="noopener">${title}</a>` : title;
  const objectives = getArray(quest.objectives);
  const objectivesMarkup = objectives.length ? `<ul class="quest-objectives">${objectives.map((objective) => `<li class="${objective.isFinished ? "complete" : "muted"}">${escapeHtml(objective.text ?? "")}</li>`).join("")}</ul>` : "";
  const status = quest.isComplete ? "Ready to turn in" : `Level ${escapeHtml(quest.level ?? "?")}`;
  return `<article class="data-row"><div class="data-row-title">${titleMarkup}${objectivesMarkup}</div><span class="${quest.isComplete ? "complete" : "muted"}">${status}</span></article>`;
}

function renderCompletedQuests() {
  const completedQuests = getArray(getCharacter().completedQuests);
  if (!completedQuests.length) return `<h2 class="section-title">Completed quests</h2><div class="empty-state">No completed quests saved yet. Press Update Site in game.</div>`;
  const rows = completedQuests.map((quest) => {
    const knownName = quest.title || questNamesById[quest.id];
    const lookupAttributes = knownName ? "" : ` data-quest-id="${escapeHtml(quest.id)}"`;
    const link = `https://www.wowhead.com/classic/quest=${encodeURIComponent(quest.id)}`;
    return `<article class="data-row"><div class="data-row-title"><a href="${link}" target="_blank" rel="noopener"${lookupAttributes}>${escapeHtml(knownName ?? `Quest ${quest.id}`)}</a></div><span class="muted">#${escapeHtml(quest.id)}</span></article>`;
  }).join("");
  return `<h2 class="section-title">Completed quests (${completedQuests.length})</h2><div class="data-list">${rows}</div>`;
}

function renderDebug() {
  const errors = getCharacter().sectionErrors ?? {};
  const errorEntries = Object.entries(errors);
  const errorMarkup = errorEntries.length ? `<div class="error-list"><strong>Section errors</strong><ul>${errorEntries.map(([section, error]) => `<li>${escapeHtml(section)}: ${escapeHtml(error)}</li>`).join("")}</ul></div>` : `<p class="muted">No section errors reported.</p>`;
  tabContent.innerHTML = `${errorMarkup}<h2 class="section-title">Raw character JSON</h2><pre class="debug-json">${escapeHtml(JSON.stringify(getCharacter(), null, 2))}</pre>`;
}

function renderTabContent() {
  const renderers = { inventory: renderInventory, gear: renderGear, stats: renderStats, talents: renderTalents, skills: renderSkills, reputation: renderReputation, quests: renderQuests, debug: renderDebug };
  (renderers[pageState.activeTab] ?? renderInventory)();
  fillMissingItemIcons();
  fillMissingQuestNames();
}

function renderPage() {
  renderCharacterPicker();
  renderHeader();
  renderSummary();
  renderTabs();
  renderTabContent();
}

async function loadCharacterData() {
  const requestedSample = new URLSearchParams(window.location.search).get("sample") === "1";
  const dataFile = requestedSample ? "sample-data.json" : "data.json";
  try {
    const response = await fetch(`${dataFile}?t=${Date.now()}`, { cache: "no-store" });
    if (!response.ok) throw new Error(`Unable to load ${dataFile}: HTTP ${response.status}`);
    const loadedData = await response.json();
    pageState.data = loadedData;
    pageState.characters = loadedData.characters && typeof loadedData.characters === "object" ? loadedData.characters : {};
    const savedCharacterKey = localStorage.getItem("inventoryReporterCharacter");
    pageState.characterKey = pageState.characters[savedCharacterKey] ? savedCharacterKey : Object.keys(pageState.characters)[0] ?? "";
    if (!Object.keys(pageState.characters).length) {
      tabContent.innerHTML = `<div class="empty-state">No character data found. Run the sync script to create data.json.</div>`;
      return;
    }
    renderPage();
    document.querySelector("#lastRefresh").textContent = `Refreshed ${new Date().toLocaleTimeString()}`;
  } catch (error) {
    tabContent.innerHTML = `<div class="empty-state">${escapeHtml(error.message)}</div>`;
  }
}

loadCharacterData();
window.setInterval(loadCharacterData, 60000);
