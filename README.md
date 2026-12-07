# WoW Forever addons

This repository contains WoW Forever addons and a static character site that displays data saved by Inventory Reporter.

- [Browse addon guides and downloads](https://mattdoescode.github.io/wow-addons/addons/)
- [Download the latest release](https://github.com/mattdoescode/wow-addons/releases/latest)

## Install an addon

Download an addon zip from the latest release and unzip it into `World of Warcraft\_forever_\Interface\AddOns`. Restart WoW and enable the addon in the AddOns list. The [Addons page](https://mattdoescode.github.io/wow-addons/addons/) has addon commands and setup details.

## Release

Create and push a version tag. The release workflow builds one zip per addon and an `AllAddons.zip` archive.

```powershell
git tag v1.1.0
git push origin v1.1.0
```

## Run checks locally

Use Python 3.12 and Node.js 20. Lua syntax validation installs `luaparse` into a temporary folder.

```powershell
python tools/check_addons.py
python -m unittest discover -s tools
python -m unittest discover -s sync
```

## Host your own character site

Fork this repository, install Git and Python 3.12, then run `git clone https://github.com/<you>/wow-addons` and `python sync/setup.py` from that folder. In GitHub Settings > Pages, choose "Deploy from a branch", your current branch, and `/docs`. For complete setup steps, see [Get your own character site](https://mattdoescode.github.io/wow-addons/addons/).
