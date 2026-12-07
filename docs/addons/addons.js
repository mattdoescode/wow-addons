const addonCards = document.querySelector("#addonCards");

function escapeHtml(value) {
  return String(value ?? "").replace(/[&<>"']/g, (character) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[character]);
}

function renderAddon(addon) {
  const screenshotMarkup = addon.screenshot
    ? `<img class="addon-screenshot" src="${escapeHtml(addon.screenshot)}" alt="${escapeHtml(addon.title)} screenshot" loading="lazy">`
    : "";
  const commandRows = (addon.commands ?? []).map((entry) => `<tr><th scope="row"><code>${escapeHtml(entry.command)}</code></th><td>${escapeHtml(entry.description)}</td></tr>`).join("");
  const commandsMarkup = commandRows
    ? `<div class="commands-wrap"><table class="commands-table"><caption>Commands</caption><tbody>${commandRows}</tbody></table></div>`
    : "";
  return `<article class="panel addon-card">${screenshotMarkup}<div class="addon-card-content"><div class="addon-heading"><div><span class="eyebrow">VERSION ${escapeHtml(addon.version)}</span><h2>${escapeHtml(addon.title)}</h2></div><span class="interface-tag">Interface ${escapeHtml(addon.interface)}</span></div><p class="addon-summary">${escapeHtml(addon.summary)}</p><div class="addon-actions"><a class="button-link download-button" href="${escapeHtml(addon.downloadUrl)}">Download</a><a class="guide-link" href="${escapeHtml(addon.readmeUrl)}">Read the full guide</a></div>${commandsMarkup}</div></article>`;
}

async function loadAddons() {
  try {
    const response = await fetch("addons.json", { cache: "no-store" });
    if (!response.ok) throw new Error(`Unable to load addons: HTTP ${response.status}`);
    const manifest = await response.json();
    const addons = Array.isArray(manifest.addons) ? manifest.addons : [];
    addonCards.innerHTML = addons.length
      ? addons.map(renderAddon).join("")
      : '<div class="panel empty-state">No addons are available yet.</div>';
    addonCards.querySelectorAll(".addon-screenshot").forEach((image) => image.addEventListener("error", () => image.remove(), { once: true }));
  } catch (error) {
    addonCards.innerHTML = `<div class="panel empty-state">${escapeHtml(error.message)}</div>`;
  }
}

loadAddons();
