# WoW Forever addons

Small addons for the WoW Forever client (`_forever_`, Interface 16001), plus a character website that shows what your characters carry, wear and know.

**[Addons page](https://mattdoescode.github.io/wow-addons/addons/)** · **[Latest release](https://github.com/mattdoescode/wow-addons/releases/latest)** · **[Example character site](https://mattdoescode.github.io/wow-addons/?sample=1)**

| Addon | What it does | Download |
|---|---|---|
| [Sell or List](addons/SellOrList/README.md) | Adds a line to every item tooltip: sell it to a vendor, or list it on the auction house and how much more the AH pays after cut and deposit. Prices from TSM, Auctionator, or its own scans. | [SellOrList.zip](https://github.com/mattdoescode/wow-addons/releases/latest/download/SellOrList.zip) |
| [Inventory Reporter](addons/InventoryReporter/README.md) | Saves every character's bags, bank, gear, stats, talents, skills, reputation, quests and gold for the character site. Creates an "Update Site" macro. The site shows item icons and empty bag slots. | [InventoryReporter.zip](https://github.com/mattdoescode/wow-addons/releases/latest/download/InventoryReporter.zip) |

Both at once: [AllAddons.zip](https://github.com/mattdoescode/wow-addons/releases/latest/download/AllAddons.zip)

![Inventory tab of the character site](docs/addons/img/inventory-reporter.png)

## Install an addon

1. Download the zip.
2. Unzip it into `World of Warcraft\_forever_\Interface\AddOns`, so you end up with `AddOns\SellOrList\SellOrList.toc`.
3. Restart WoW and tick the addon in the AddOns list on the character screen.

Type `/sol` or `/invreport help` in game for commands. Each addon's README has the full guide.

## Get your own character site

The site is static (GitHub Pages). A small Python script on your PC watches the file WoW saves and pushes it to your repo.

1. Fork this repository on GitHub.
2. Install [Git](https://git-scm.com/download/win) and [Python 3.12](https://www.python.org/downloads/), then:
   ```powershell
   git clone https://github.com/<you>/wow-addons
   cd wow-addons
   python sync/setup.py --player <name> --dry-run   # shows what it will do
   python sync/setup.py --player <name>
   ```
   Setup finds your WoW folder, links the addons into AddOns, clears the example character data, and adds the sync to Windows Startup.
3. In your fork go to Settings > Pages, choose "Deploy from a branch", your current branch, folder `/docs`.
4. Restart WoW fully, log in, and press the "Update Site" macro (or `/reload`). Your site is `https://<you>.github.io/wow-addons/`.

WoW only writes addon data on `/reload`, logout or exit, so the site updates about a minute after one of those. If WoW is installed somewhere unusual, pass `--wow-path "D:\Games\World of Warcraft"` to `setup.py` and `sync.py`. The sync log is `sync/sync.log`.

## Play with friends (party site)

The owner invites friends as collaborators in GitHub repo Settings > Collaborators. Each friend installs [Git for Windows](https://git-scm.com/download/win) and [Python 3.12](https://www.python.org/downloads/), then runs:

```powershell
git clone https://github.com/mattdoescode/wow-addons
cd wow-addons
python sync/setup.py --player <name>
```

Restart WoW, then press Update Site. The first push opens a browser sign-in once. Each PC writes only its own player file. The party page is https://mattdoescode.github.io/wow-addons/party/. The owner must set Settings > Pages > Source to "GitHub Actions" once. Collaborators can push code too, so only invite trusted friends.

## WoW Forever client notes

The Forever client (Interface 16001) runs on a modern engine with a classic-era game. Several classic globals are gone, so the addons use the modern equivalents:

| Need | Classic global gap | Used instead |
|---|---|---|
| Item info | `GetItemInfo` | `C_Item.GetItemInfo` |
| Skills | `GetSkillLineInfo` | `C_SkillInfo.GetSkillLineInfo` |
| Talents | `GetTalentTabInfo`, `GetTalentInfo` | `C_ClassTalents` + `C_Traits` |
| Character name | `UnitName` only reads the first return value | `UnitName` first name plus surname (second return value) |

Every collector runs in `pcall`; a failure shows on the site's Debug tab instead of breaking the save.

## Repository layout

| Path | Contents |
|---|---|
| `addons/<Name>/` | One folder per addon: `.toc`, `.lua`, and a `README.md` whose front matter feeds the Addons page |
| `docs/` | GitHub Pages site: character dashboard (`index.html`) and Addons page (`addons/`) |
| `sync/` | `sync.py` (SavedVariables to `docs/data/players/<player>.json`, commit, push), `setup.py` (player setup), tests |
| `tools/` | `build_addons_manifest.py` (regenerates `docs/addons/addons.json`), `check_addons.py` |
| `.github/workflows/` | `check.yml` on every push, `release.yml` on version tags |

## Adding an addon

Create `addons/<Name>/<Name>.toc` with `## Interface`, `## Title`, `## Notes`, `## Version` and `## X-Website`, plus a `README.md` that starts with front matter (`title`, `summary`, `screenshot`, one `command: /cmd | description` line per command). Then run `python tools/build_addons_manifest.py`. The check workflow fails if any of that is missing or stale.

## Release

```powershell
git tag v1.1.0
git push origin v1.1.0
```

The release workflow stamps the version into every `.toc`, builds one zip per addon plus `AllAddons.zip`, and publishes a GitHub Release. Download links always point at the latest release.

## Run checks locally

Python 3.12 and Node.js 20 (Lua syntax checking installs `luaparse` into a temporary folder).

```powershell
python tools/check_addons.py
python -m unittest discover -s tools
python -m unittest discover -s sync
```
