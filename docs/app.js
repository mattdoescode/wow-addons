import { escapeHtml, formatCopper, formatDuration, getArray, getNumber, getItemMarketValue, getItemVendorValue, getBagItems, getAllItems, fillMissingItemIcons, fillMissingQuestNames, renderItemIcon, renderItem, loadPartyData, getQuestNameCache } from "./shared.js";
const tabDefinitions = [
  ["inventory", "Inventory"],
  ["gear", "Gear"],
  ["stats", "Stats"],
  ["talents", "Talents"],
  ["abilities", "Abilities"],
  ["skills", "Professions / Skills"],
  ["reputation", "Reputation"],
  ["quests", "Quests"],
  ["debug", "Debug"],
];
const classColors = { Warrior: "#c69b6d", Paladin: "#f48cba", Hunter: "#aad372", Rogue: "#fff468", Priest: "#ffffff", Shaman: "#0070dd", Mage: "#3fc7eb", Warlock: "#8788ee", Druid: "#ff7c0a" };
const pageState = { characters: {}, playersByKey: {}, characterKey: "", activeTab: "inventory", sortBy: "value", filterText: "", groupIdentical: false };
const characterControls = document.querySelector("#characterControls");
const characterHeader = document.querySelector("#characterHeader");
const summaryCards = document.querySelector("#summaryCards");
const tabNavigation = document.querySelector("#tabNavigation");
const tabContent = document.querySelector("#tabContent");
function getCharacter() {
  return pageState.characters[pageState.characterKey] ?? {};
}

function getIdentity() {
  return getCharacter().identity ?? {};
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
  const players = [...new Set(Object.values(pageState.playersByKey))].sort((firstPlayer, secondPlayer) => firstPlayer.localeCompare(secondPlayer));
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
    const currentUrl = new URL(window.location.href);
    currentUrl.searchParams.set("character", pageState.characterKey);
    window.history.replaceState({}, "", currentUrl);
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

function renderEmptySlots(emptySlotCount) {
  if (emptySlotCount <= 0) return "";
  const emptySlots = Array.from({ length: emptySlotCount }, () => '<span class="empty-slot"></span>').join("");
  return `<div class="empty-slot-row" aria-label="${emptySlotCount} empty slots">${emptySlots}</div>`;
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

function describeTrainerStatus(status) {
  const labels = { available: "Can buy now", unavailable: "Not yet", used: "Already known" };
  return labels[status] ?? status ?? "Unknown";
}

function renderTrainerVisit(trainerVisit) {
  if (!trainerVisit) {
    return `<p class="empty-state">Open any trainer in game and the next sync shows what it offers here.</p>`;
  }
  const services = getArray(trainerVisit.services);
  const statusOrder = ["available", "unavailable", "used"];
  const groups = statusOrder.map((status) => [status, services.filter((service) => service.status === status)]).filter(([, groupServices]) => groupServices.length);
  const rows = groups.map(([status, groupServices]) => `<article class="data-row header-row"><div class="data-row-title">${escapeHtml(describeTrainerStatus(status))} (${groupServices.length})</div></article>${groupServices.map((service) => `<article class="data-row"><div class="data-row-main"><div class="data-row-title">${escapeHtml(service.name)}${service.rank ? ` <span class="muted">${escapeHtml(service.rank)}</span>` : ""}</div>${service.levelRequired ? `<div class="data-row-detail">Level ${escapeHtml(service.levelRequired)}</div>` : ""}${service.requiredSkillRank ? `<div class="data-row-detail">Needs ${escapeHtml(service.requiredSkillName ?? "skill")} ${escapeHtml(service.requiredSkillRank)}</div>` : ""}</div><span>${service.costInCopper ? formatCopper(service.costInCopper) : ""}</span></article>`).join("")}`).join("");
  return `<p class="data-row-detail">${escapeHtml(trainerVisit.trainerName ?? "Trainer")}, seen ${escapeHtml(trainerVisit.savedAt ?? "")}</p><div class="data-list">${rows}</div>`;
}

function renderSpellbook(spells) {
  if (!spells.length) {
    return `<p class="empty-state">No spellbook saved yet. Update Inventory Reporter, then /invreport in game.</p>`;
  }
  const tabNames = [...new Set(spells.map((spell) => spell.tab ?? "Spells"))];
  return `<div class="data-list">${tabNames.map((tabName) => {
    const tabSpells = spells.filter((spell) => (spell.tab ?? "Spells") === tabName);
    return `<article class="data-row header-row"><div class="data-row-title">${escapeHtml(tabName)} (${tabSpells.length})</div></article>${tabSpells.map((spell) => `<article class="data-row"><div class="data-row-title">${escapeHtml(spell.name)}${spell.rank ? ` <span class="muted">${escapeHtml(spell.rank)}</span>` : ""}</div><span>${spell.isKnown === false ? "Not learned" : spell.isPassive ? "Passive" : ""}</span></article>`).join("")}`;
  }).join("")}</div>`;
}

function renderAbilities() {
  const character = getCharacter();
  tabContent.innerHTML = `<h2 class="section-title">Last trainer visit</h2>${renderTrainerVisit(character.lastTrainerVisit)}<h2 class="section-title">Spellbook</h2>${renderSpellbook(getArray(character.spellbook))}<h2 class="section-title">Action bars</h2>${renderStatusList(getArray(character.actionBars), (action) => action.name ?? `${action.actionType} ${action.actionId}`, (action) => `Slot ${escapeHtml(action.slot)}`)}`;
}

const SKILL_UP_CHANCE_BY_DIFFICULTY = { orange: "Orange, always a point", yellow: "Yellow, usually a point", green: "Green, rarely a point", gray: "Gray, no points" };

function describeRecipeDifficulty(recipe) {
  if (!recipe.isLearned) return "Not learned";
  return SKILL_UP_CHANCE_BY_DIFFICULTY[recipe.difficulty] ?? "";
}

function renderStatusList(entries, describeName, describeStatus) {
  if (!entries.length) return `<p class="empty-state">Not saved yet. /invreport in game.</p>`;
  return `<div class="data-list">${entries.map((entry) => `<article class="data-row"><div class="data-row-title">${escapeHtml(describeName(entry))}</div><span>${describeStatus(entry)}</span></article>`).join("")}</div>`;
}

function renderProfessionRecipes(professionRecipes) {
  const professions = Object.values(professionRecipes ?? {}).filter((profession) => profession && profession.professionName);
  if (!professions.length) {
    return `<p class="empty-state">Open each profession window in game (Cooking, Engineering, First Aid, Smelting), then /invreport, and its recipes show here.</p>`;
  }
  return professions.map((profession) => {
    const recipes = getArray(profession.recipes);
    const learnedRecipes = recipes.filter((recipe) => recipe.isLearned);
    const unlearnedRecipes = recipes.filter((recipe) => !recipe.isLearned);
    const renderRecipe = (recipe) => `<article class="data-row"><div class="data-row-title">${escapeHtml(recipe.name)}${recipe.craftableCount != null ? ` <span class="muted">can make ${escapeHtml(recipe.craftableCount)}</span>` : ""}</div><span>${escapeHtml(describeRecipeDifficulty(recipe))}</span></article>`;
    const skillText = profession.skillLevel != null ? `, skill ${escapeHtml(profession.skillLevel)} / ${escapeHtml(profession.maxSkillLevel ?? "?")}` : "";
    const unlearnedRows = unlearnedRecipes.length ? `<article class="data-row header-row"><div class="data-row-title">Not learned yet (${unlearnedRecipes.length})</div></article>${unlearnedRecipes.map(renderRecipe).join("")}` : "";
    return `<h3 class="section-title">${escapeHtml(profession.professionName)}</h3><p class="data-row-detail">Seen ${escapeHtml(profession.savedAt ?? "")}${skillText}</p><div class="data-list"><article class="data-row header-row"><div class="data-row-title">Known (${learnedRecipes.length})</div></article>${learnedRecipes.map(renderRecipe).join("")}${unlearnedRows}</div>`;
  }).join("");
}

function renderSkills() {
  const character = getCharacter();
  const skills = getArray(character.skills);
  if (!skills.length) {
    tabContent.innerHTML = `<div class="empty-state">Profession and skill data is unavailable</div>`;
    return;
  }
  tabContent.innerHTML = `<h2 class="section-title">Professions and skills</h2><div class="data-list">${skills.map((skill) => `<article class="data-row${skill.isHeader ? " header-row" : ""}"><div class="data-row-title">${escapeHtml(skill.name ?? "Unknown skill")}</div><span>${skill.isHeader ? "" : `${escapeHtml(skill.rank ?? 0)} / ${escapeHtml(skill.maxRank ?? "?")}`}</span></article>`).join("")}</div><h2 class="section-title">Profession spells</h2>${renderStatusList(getArray(character.professionSpells), (spell) => spell.name ?? `Spell ${spell.spellId}`, (spell) => (spell.isKnown ? "Known" : "Not known"))}<h2 class="section-title">Recipes you know</h2>${renderProfessionRecipes(character.professionRecipes)}<h2 class="section-title">Addons</h2>${renderStatusList(getArray(character.addons), (addon) => addon.name ?? "Unknown addon", (addon) => (addon.isLoaded ? "Loaded" : "Not loaded"))}`;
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
    const knownName = quest.title || getQuestNameCache()[quest.id];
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
  const renderers = { inventory: renderInventory, gear: renderGear, stats: renderStats, talents: renderTalents, abilities: renderAbilities, skills: renderSkills, reputation: renderReputation, quests: renderQuests, debug: renderDebug };
  (renderers[pageState.activeTab] ?? renderInventory)();
  fillMissingItemIcons(tabContent);
  fillMissingQuestNames(tabContent);
}

function renderPage() {
  renderCharacterPicker();
  renderHeader();
  renderSummary();
  renderTabs();
  renderTabContent();
}

async function loadCharacterData() {
  const query = new URLSearchParams(window.location.search);
  const dataBase = query.get("sample") === "1" ? "sample-party" : "data";
  try {
    const partyCharacters = await loadPartyData(dataBase);
    pageState.characters = Object.fromEntries(partyCharacters.map(({ key, record }) => [key, record]));
    pageState.playersByKey = Object.fromEntries(partyCharacters.map(({ key, player }) => [key, player]));
    const requestedCharacterKey = query.get("character");
    const savedCharacterKey = localStorage.getItem("inventoryReporterCharacter");
    const firstCharacterKey = Object.keys(pageState.characters)[0] ?? "";
    pageState.characterKey = pageState.characters[requestedCharacterKey] ? requestedCharacterKey : pageState.characters[savedCharacterKey] ? savedCharacterKey : firstCharacterKey;
    if (!Object.keys(pageState.characters).length) {
      tabContent.innerHTML = `<div class="empty-state">No character data found. Run the sync script to create player data files.</div>`;
      return;
    }
    localStorage.setItem("inventoryReporterCharacter", pageState.characterKey);
    renderPage();
    document.querySelector("#lastRefresh").textContent = `Refreshed ${new Date().toLocaleTimeString()}`;
  } catch (error) {
    tabContent.innerHTML = `<div class="empty-state">${escapeHtml(error.message)}</div>`;
  }
}
loadCharacterData();
window.setInterval(loadCharacterData, 60000);
