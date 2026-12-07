const ICON_BASE_URL = "https://wow.zamimg.com/images/wow/icons/large/";
const FALLBACK_ICON_NAME = "inv_misc_questionmark";
const ICON_CACHE_KEY = "inventoryReporterIconNames";
const QUEST_NAME_CACHE_KEY = "inventoryReporterQuestNames";
const iconNamesByItemId = JSON.parse(localStorage.getItem(ICON_CACHE_KEY) || "{}");
const questNamesById = JSON.parse(localStorage.getItem(QUEST_NAME_CACHE_KEY) || "{}");

export function escapeHtml(value) {
  return String(value ?? "").replace(/[&<>"']/g, (character) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[character]);
}

export function getArray(value) {
  if (Array.isArray(value)) return value;
  if (value && typeof value === "object") return Object.values(value);
  return [];
}

export function getNumber(value) {
  const parsedValue = Number(value);
  return Number.isFinite(parsedValue) ? parsedValue : 0;
}

export function formatCopper(copperAmount) {
  const safeCopper = Math.max(0, Math.floor(getNumber(copperAmount)));
  const goldAmount = Math.floor(safeCopper / 10000);
  const silverAmount = Math.floor((safeCopper % 10000) / 100);
  const copperRemainder = safeCopper % 100;
  return `<span class="gold">${goldAmount}g</span> <span class="silver">${silverAmount}s</span> <span class="copper">${copperRemainder}c</span>`;
}

export function formatDuration(seconds) {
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

export function getItemMarketValue(item) {
  return getNumber(item.marketValueInCopper) * Math.max(1, getNumber(item.count) || 1);
}

export function getItemVendorValue(item) {
  return getNumber(item.vendorPriceInCopper) * Math.max(1, getNumber(item.count) || 1);
}

export function getBagItems(bags) {
  return getArray(bags).flatMap((bag) => getArray(bag.items));
}

export function getAllItems(character) {
  const bagItems = getBagItems(character.bags);
  const bankItems = getBagItems(character.bank?.bags);
  return [...bagItems, ...bankItems, ...getArray(character.equipment)];
}

export function iconUrlFor(iconName) {
  return `${ICON_BASE_URL}${encodeURIComponent(iconName)}.jpg`;
}

function createTooltipLookup({ tooltipKind, cacheKey, cachedValuesById, readTooltipValue, fallbackValue }) {
  const pendingLookupsById = new Map();
  return (lookupId) => {
    if (pendingLookupsById.has(lookupId)) return pendingLookupsById.get(lookupId);
    const lookup = fetch(`https://nether.wowhead.com/tooltip/${tooltipKind}/${encodeURIComponent(lookupId)}?dataEnv=4&locale=0`)
      .then((response) => (response.ok ? response.json() : {}))
      .then((tooltip) => readTooltipValue(tooltip) || fallbackValue)
      .catch(() => fallbackValue)
      .then((resolvedValue) => {
        if (!resolvedValue) return null;
        cachedValuesById[lookupId] = resolvedValue;
        localStorage.setItem(cacheKey, JSON.stringify(cachedValuesById));
        return resolvedValue;
      });
    pendingLookupsById.set(lookupId, lookup);
    return lookup;
  };
}

export const lookUpIconName = createTooltipLookup({ tooltipKind: "item", cacheKey: ICON_CACHE_KEY, cachedValuesById: iconNamesByItemId, readTooltipValue: (tooltip) => tooltip.icon, fallbackValue: FALLBACK_ICON_NAME });

export function fillMissingItemIcons(rootElement) {
  rootElement.querySelectorAll("img.item-icon[data-item-id]:not([data-resolved])").forEach((iconImage) => {
    const itemId = iconImage.dataset.itemId;
    lookUpIconName(itemId).then((iconName) => {
      iconImage.src = iconUrlFor(iconName);
      iconImage.dataset.resolved = "true";
    });
  });
}

export const lookUpQuestName = createTooltipLookup({ tooltipKind: "quest", cacheKey: QUEST_NAME_CACHE_KEY, cachedValuesById: questNamesById, readTooltipValue: (tooltip) => tooltip.name, fallbackValue: null });

export function fillMissingQuestNames(rootElement) {
  rootElement.querySelectorAll("[data-quest-id]:not([data-resolved])").forEach((questLink) => {
    lookUpQuestName(questLink.dataset.questId).then((questName) => {
      questLink.dataset.resolved = "true";
      if (questName) questLink.textContent = questName;
    });
  });
}

export function renderItemIcon(item, quality = item.quality) {
  const knownIconName = item.id ? iconNamesByItemId[item.id] : FALLBACK_ICON_NAME;
  const resolvedAttribute = knownIconName ? " data-resolved=\"true\"" : "";
  const itemIdAttribute = item.id ? ` data-item-id="${escapeHtml(item.id)}"` : "";
  const safeQuality = Math.min(5, Math.max(0, Math.floor(getNumber(quality))));
  return `<img class="item-icon quality-border-${safeQuality}" src="${iconUrlFor(knownIconName || FALLBACK_ICON_NAME)}" alt="" width="36" height="36" loading="lazy"${itemIdAttribute}${resolvedAttribute}>`;
}

export function renderItem(item) {
  const quality = Math.min(5, Math.max(0, Math.floor(getNumber(item.quality))));
  const count = Math.max(1, getNumber(item.count) || 1);
  const verdict = item.verdict === "auction" ? ["List on AH", "auction"] : item.verdict === "vendor" ? ["Vendor", "vendor"] : ["Unknown", "unknown"];
  const link = item.id ? `https://www.wowhead.com/classic/item=${encodeURIComponent(item.id)}` : "#";
  const name = escapeHtml(item.name ?? `Item ${item.id ?? "?"}`);
  return `<article class="item-card">${renderItemIcon(item, quality)}<div class="item-body"><div class="item-top"><span class="item-name quality-${quality}"><a href="${link}" target="_blank" rel="noopener">${name}</a></span><span class="item-count">×${count}</span></div><div class="item-values"><span>Market ${formatCopper(getItemMarketValue(item))}</span><span>Vendor ${formatCopper(getItemVendorValue(item))}</span></div><span class="verdict verdict-${verdict[1]}">${verdict[0]}</span></div></article>`;
}

export async function loadPartyData(baseUrl) {
  const manifestResponse = await fetch(`${baseUrl}/index.json`, { cache: "no-store" });
  if (!manifestResponse.ok) throw new Error(`Unable to load ${baseUrl}/index.json: HTTP ${manifestResponse.status}`);
  const manifest = await manifestResponse.json();
  const playerFiles = await Promise.all(getArray(manifest.players).map(async (playerEntry) => {
    const playerResponse = await fetch(`${baseUrl}/${playerEntry.file}`, { cache: "no-store" });
    if (!playerResponse.ok) throw new Error(`Unable to load ${playerEntry.file}: HTTP ${playerResponse.status}`);
    return playerResponse.json();
  }));
  return playerFiles.flatMap((playerFile) => Object.entries(playerFile.characters ?? {}).map(([key, record]) => ({ player: playerFile.player, key, record })));
}

export function getQuestNameCache() {
  return questNamesById;
}
