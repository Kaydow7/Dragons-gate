<p align="center">
  <img src="assets/kaydow7.svg" width="460" alt="A cyan cat peeks over the name Kaydow7 in magenta block letters.">
</p>

# Dragon's Gate | Scripts, Packages & Utilities

I’m [Kaydow7](https://github.com/Kaydow7). I build [Mudlet](https://www.mudlet.org/) tools for [Dragon’s Gate](https://www.dragons-gate.com/) players. I focus on everyday tasks, keyboard navigation, and windows that adapt to your preferred text size.

New to the game? The [Dragon’s Gate command manual](https://www.dragons-gate.com/manual/commands/) covers logging in, moving around, and talking to other players.

## Available packages

**Author** [Kaydow7](https://github.com/Kaydow7) · [Repository changelog](CHANGELOG.md) · [Third-party credits](#credits)

DGateWizardPanel and DGWiz Chat work independently. Install both to dock the chat window alongside the status panel. For DGSell, use the 0.18.2 download for regular play. The 0.19.0 source is still in testing.

| Package | What it does | Download |
| --- | --- | --- |
| [Discord Presence](Discord/README.md) | Preview and customize the activity on your Discord profile. | [v2.0.0 (.mpackage)](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/Discord/dist/discord-presence.mpackage) |
| [DGSell](dgsell/README.md) | Select items in your inventory or bags to appraise, sell, or haggle in batches. | [v0.18.2 (.mpackage)](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/dgsell/dist/DGSell.mpackage) |
| [DGateWizardPanel](DGateWizardPanel/README.md) | Bring back the 2001 Dragon’s Gate Wizard panel: status bars, compass, posture, roundtime, and gear icons. | [v1.13.1 (.mpackage)](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/DGateWizardPanel/dist/DGateWizardPanel.mpackage) |
| [DGWiz Chat](DGWizChat/README.md) | Sort game chat into tabs in a Wizard-style window, with saved history, sounds, and an Arrivals window. | [v1.5.3 (.xml)](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/DGWizChat/dist/DGWizChat.xml) |
| [Pathfinder](pathfinder/README.md) | Preview routes and walk to saved rooms using your Mudlet map. | [v0.1.1 (.mpackage)](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/pathfinder/dist/Pathfinder.mpackage) |
| [Reroller](Reroller/README.md) | Reroll character stats until all 11 ratings meet your minimums. | [v1.2.2 (.mpackage)](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/Reroller/dist/Reroller.mpackage) |

<details>
<summary>Preview Discord Presence</summary>

![Discord Presence in Custom mode with party size and a return countdown enabled.](assets/discord-presence.png)

*Offline preview of the v2.0.0 editor with sample data. The window uses your Mudlet profile’s font.*

</details>

## Install your first package

1. Download the package file from the table above. For the `.xml` file, right-click the link and choose **Save Link As**.
2. Open your Dragon’s Gate profile in Mudlet. In **Package Manager**, choose **Install from file** and select the file you downloaded.
3. Enter the command for your package in Mudlet.

| Package | Start here | Check your setup |
| --- | --- | --- |
| DGSell | `dgsell` | `dgsell status` shows the current mode. |
| DGateWizardPanel | `dgInterface options` | `dgInterface preview` shows sample values. Use `dgInterface refresh` to restore live data. |
| DGWiz Chat | `dgchat options` | `dgchat help` lists the available commands. |
| Discord Presence | `.discord` | `.discord status` shows the installed version and update source. |
| Pathfinder | `/walk gui` | `/walk here` shows your current room. |
| Reroller | `/rr` | `/rr version` shows the installed version. |

### DGSell

Type `dgsell` to open your inventory. Select items from your inventory or bags to preview a sale, haggle, or check a shop’s offer. Each session starts in **dry-run**. Use `dgsell status` to check your version and mode, `dgsell help` for commands, and `dgsell stop` to cancel a run.

#### Updating DGSell

DGSell 0.18.2 checks a **local folder**. It does not download updates from GitHub automatically.

1. Type `dgsell options` and look under **Updates** for your folder. The default is `DGSell-update` inside your Mudlet profile. A saved folder takes priority.
2. Download [DGSell.mpackage](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/dgsell/dist/DGSell.mpackage) and [DGSell-version.txt](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/dgsell/dist/DGSell-version.txt) from the same release. Save both in that folder with their original names.
3. Run `dgsell update check`. If it finds a newer version, finish any active run and type `dgsell update`. Confirm the installed version with `dgsell status`.

If you keep a local copy of this repository, you can point DGSell directly at its `dgsell/dist` folder with `dgsell update from "<full path to the folder>"`. Keep that copy up to date. A GitHub URL won’t work as the folder path.

[Player guide](dgsell/README.md) · [Release notes](dgsell/Changelog%20before%20live.md) · [Source code](dgsell/src/)

### Discord Presence

Type `.discord` in Mudlet. Choose **Custom**, enter your details, and select **Exploring** to try a preset. Review **Activity preview** before you click **Apply**.

You can preview a draft without sharing it. To publish your activity, enable Discord integration in Mudlet and allow Lua to update the fields you want to share. See the [privacy notes](Discord/README.md#privacy) for details.

#### Discord Presence help and updates

| In Mudlet | What happens |
| --- | --- |
| `.discord help` | Opens the built-in guide. |
| `.discord status` | Shows your installed version, update source, and available version. |
| `.discord update` | Installs an available update. Finish editing and run `.discord off` first. |

[Release notes](Discord/CHANGELOG.md) · [Update instructions](Discord/README.md#updates) · [All commands](Discord/README.md#commands-and-removal)

### DGateWizardPanel

Type `dgInterface help` for the commands, or `dgInterface options` to change the panel’s size, position, and colors. Use `dgInterface dryrun on` to print icon and compass commands instead of sending them.

[Player guide](DGateWizardPanel/README.md) · [Release notes](DGateWizardPanel/CHANGELOG.md) · [Source code](DGateWizardPanel/src/)

### DGWiz Chat

Type `dgchat options` to choose tabs, sounds, and colors, or `dgchat help` for the commands. It works on its own or docked with DGateWizardPanel. Don’t run it alongside another chat capture package.

[Player guide](DGWizChat/README.md) · [All commands](DGWizChat/cmdList.md) · [Release notes](DGWizChat/CHANGELOG.md) · [Source code](DGWizChat/src/)

The panel and chat both update from local files. Save the download in its update folder inside your Mudlet profile, then run the matching command. A custom path you set earlier takes priority.

| File in your profile | Update command |
| --- | --- |
| `DGateWizardPanel-update/DGateWizardPanel.mpackage` | `dgInterface update` |
| `DGWizChat-update/DGWizChat.xml` | `dgchat update` |

### Pathfinder

Pathfinder needs a connected Mudlet map and GMCP room updates. Type `look`, then `/walk here` to confirm your location. Save a shortcut with `/walk mark home`. After moving away, use `/walk home` to preview the route.

Each profile load starts in **dry-run**. Use `/walk live on` to enable movement, `/walk stop` to cancel a walk and `/walk live off` to return to previews. Only one package should handle `/walk`.

[Player guide](pathfinder/README.md) · [Release notes](pathfinder/CHANGELOG.md) · [Source code](pathfinder/src/)

### Reroller

Reroller works on its own in Mudlet 4.10 or newer. Disable any older reroll helper before you begin.

1. At the character creation stat screen, type `/rr` and set a minimum from 1 to 9 for each of the 11 stats.
2. Select **Start rerolling**. Each new roll replaces the previous one. Reroller stops when all 11 ratings meet your minimums on the same roll.
3. Review the matching roll. To stop early, select **Stop rerolling** or type `/rr stop`.

For a manual update, stop the run and install the [latest Reroller.mpackage](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/Reroller/dist/Reroller.mpackage) through Mudlet’s Package Manager. If you keep a [local copy of the release files](Reroller/README.md#local-updates), use `/rr update check` to check it and `/rr update` to install a newer version while idle. Both commands read files on your computer.

[Player guide](Reroller/README.md) · [Rating guide](Reroller/README.md#roll-stats) · [Release notes](Reroller/CHANGELOG.md) · [Source code](Reroller/src/)


<!-- Bug reports and feature requests -->

## For developers

If you’re learning Lua, start with the [editor layout](Discord/src/ui/mainWindow.lua) and the [Discord service](Discord/src/discordService.lua). They show how to keep the interface separate from the code that talks to Discord. The [build tools](Discord/tools/) and [tests](Discord/tests/) are available as examples for your own packages.

Contributions can also include standalone apps, websites, and developer tools for Dragon’s Gate.

## Contributing

Anyone can submit a pull request, from a small correction in a guide to a new tool.

1. Fork this repository and make your changes on a new branch.
2. Test your changes. If you changed the interface, include a screenshot with sample data.
3. [Open a pull request](https://github.com/Kaydow7/Dragons-gate/compare) and describe what changed and how you tested it.

## Credits

- **Dragons Gate HUD contributors** (git author: **wizzydizzy**) wrote [Dragons Gate Player HUD](https://github.com/wizzydizzy-ctrl/dragons-gate-player-hud), shared under the MIT License. DGWiz Chat uses its chat and text-color code, and DGateWizardPanel’s roundtime tracking is adapted from it.
- **Ledbetter Associates** made the original Dragon’s Gate Wizard (© 2001), which both packages recreate. The panel uses its original art.

Full notices: [DGWiz Chat](DGWizChat/THIRD-PARTY-NOTICES.md) · [DGateWizardPanel](DGateWizardPanel/THIRD-PARTY-NOTICES.md)

## License

[MIT License](LICENSE) · Copyright © 2026 Kaydow7. The code and art listed under [Credits](#credits) keep their own copyright; the Wizard art in `DGateWizardPanel/images/` is not covered by the MIT License.

This is an independent community project. It has no official affiliation with Dragon’s Gate or Mudlet.
