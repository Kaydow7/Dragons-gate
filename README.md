<p align="center">
  <img src="assets/kaydow7.svg" width="460" alt="A cyan cat peeks over the name Kaydow7 in magenta block letters.">
</p>

# Dragon's Gate | Scripts, Packages & Utilities

I’m [Kaydow7](https://github.com/Kaydow7). I build [Mudlet](https://www.mudlet.org/) tools for [Dragon’s Gate](https://www.dragons-gate.com/) players. I focus on everyday tasks, keyboard navigation, and windows that adapt to your preferred text size.

New to the game? The [Dragon’s Gate command manual](https://www.dragons-gate.com/manual/commands/) covers logging in, moving around, and talking to other players.

## Available packages

| Package | What it does | Download |
| --- | --- | --- |
| [Discord Presence](Discord/README.md) | Preview and customize the activity on your Discord profile. | [v2.0.0 (.mpackage)](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/Discord/dist/discord-presence.mpackage) |
| [DGSell](dgsell/README.md) | Select items in your inventory or bags to appraise, sell, or haggle in batches. | [v0.18.2 (.mpackage)](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/dgsell/dist/DGSell.mpackage) |

<details>
<summary>Preview Discord Presence</summary>

![Discord Presence in Custom mode with party size and a return countdown enabled.](assets/discord-presence.png)

*Offline preview of the v2.0.0 editor with sample data. The window uses your Mudlet profile’s font.*

</details>

## Install your first package

1. Download the `.mpackage` file from the table above.
2. Open your Dragon’s Gate profile in Mudlet. In **Package Manager**, choose **Install from file** and select the file you downloaded.
3. Open the package you installed using its command below.

### DGSell

Type `dgsell` to open your inventory. Each session starts in **dry-run** so you can review a batch before selling. Use `dgsell status` to check the mode and `dgsell stop` to cancel a run. See the [DGSell guide](dgsell/README.md) for no-sell rules and [local updates](dgsell/README.md#updates).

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

<!-- Add a section for public work in progress when a project is in active development. -->
<!-- Bug reports and feature requests -->

## For developers

If you’re learning Lua, start with the [editor layout](Discord/src/ui/mainWindow.lua) and the [Discord service](Discord/src/discordService.lua). They show how to keep the interface separate from the code that talks to Discord. The [build tools](Discord/tools/) and [tests](Discord/tests/) are available as examples for your own packages.

Contributions can also include standalone apps, websites, and developer tools for Dragon’s Gate.

## Contributing

Anyone can submit a pull request, from a small correction in a guide to a new tool.

1. Fork this repository and make your changes on a new branch.
2. Test your changes. If you changed the interface, include a screenshot with sample data.
3. [Open a pull request](https://github.com/Kaydow7/Dragons-gate/compare) and describe what changed and how you tested it.

## License

[MIT License](LICENSE) · Copyright © 2026 Kaydow7

This is an independent community project. It has no official affiliation with Dragon’s Gate or Mudlet.
