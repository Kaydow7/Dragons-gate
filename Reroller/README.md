# Reroller 1.2.2

[Download Reroller.mpackage](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/Reroller/dist/Reroller.mpackage) · [Release notes](CHANGELOG.md) · [All packages](../README.md#available-packages)

Reroller rolls Dragon’s Gate character stats until all 11 ratings meet your minimums on the same roll. It stops at the matching result so you can review it. Each new roll replaces the previous one.

## Install

1. In Mudlet, open the profile you use for Dragon’s Gate. Disable any older reroll helpers to avoid running two at once.
2. Open Package Manager, select **Install**, then choose the downloaded `Reroller.mpackage` file.
3. Type `/rr` to open the form. Use Mudlet 4.10 or newer for the input fields. The package runs independently of GKW.

## Roll stats

1. Reach the stat roll screen in Dragon’s Gate.
2. Enter one number from 1 to 9 for each minimum. Every field starts at 1. A rating of Awful is below 1.
3. Select **Start rerolling** (white on black). The button changes to **Stop rerolling** (white on red) while rolling. Each completed roll that misses a minimum causes one more roll. Higher requirements can take much longer.
4. Select **Stop rerolling** or type `/rr stop` to cancel. The form’s **Close** button also stops the run.

| Rating | Meaning | Rating | Meaning | Rating | Meaning |
|---|---|---|---|---|---|
| 1 | Poor | 2 | Low | 3 | Aver |
| 4 | Fair | 5 | Good | 6 | Great |
| 7 | Excel | 8 | Superb | 9 | Godly |

## Commands

| Command | Action |
|---|---|
| `/rr` or `/rr show` | Open the form. |
| `/rr start` | Start using the current minimums. |
| `/rr start 6 1 1 5 4 6 1 1 1 1 1` | Start with 11 minimums in the order below. Works without the form. |
| `/rr stop` | Stop immediately. |
| `/rr hide` or `/rr toggle` | Hide or toggle the window. Hiding it stops the run. |
| `/rr float` | Open the floating window. |
| `/rr help` or `/rr version` | Show controls or the installed version. |
| `/rr update check` | Check the local release folder without installing. |
| `/rr update` | Install a newer local release when idle. |

The order is STR, INT, WIS, DEX, AGI, CON, CHA, WIL, PRE, PER, LUK. The example requires at least Great STR, Good DEX, Fair AGI and Great CON.

## Local updates

For a manual update, stop any active run, download the current installer above and replace Reroller in Mudlet’s Package Manager.

The built-in updater reads a local copy of the [dist folder](dist/). It needs the version file, the current package and the release archives for both the installed and new versions. If you cloned this repository, point Mudlet at your trusted local folder for this session. Replace the example path with the full path on your computer.

```lua
lua Reroller.config.updateDir = [[/path/to/Dragons-gate/Reroller/dist]]
```

Run `/rr update check` to see whether a newer version is available. Use `/rr update` while idle to install it. These commands do not download files from GitHub.

## Building from source

Run `bash tests/run.sh` with LuaJIT and PCRE2, then `python3 tools/build.py` to check the sources. Run `python3 tests/check_package.py` to verify the installer. The [manifest](src/manifest.lua) lists the scripts in load order. The [development loader](dev/loader.lua) runs the sources in a separate profile without the package installed.

Author Kaydow7
