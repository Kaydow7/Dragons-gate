# Discord Presence for Mudlet

Set the Dragon's Gate activity that appears on your Discord profile. Follow the game, write a custom activity, or show a party count and a return countdown. A live preview lets you review changes before applying them.

**[Download discord-presence.mpackage](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/Discord/dist/discord-presence.mpackage)** · [Release notes](CHANGELOG.md) · [Command reference](#commands-and-removal)

## Install

1. Download the package above and open the Mudlet profile you use for Dragon's Gate.
2. In **Package Manager**, choose **Install from file** and select **discord-presence.mpackage**.
3. Type `.discord` to open the editor. Use `.discord help` for the guide or `.discord status` to see your version and update source.

Use a Mudlet build with Geyser TextEdit, ScrollBox and Discord support. Enable Discord integration and Lua access for the fields you want to share. You can preview activity without publishing any changes.

## Updates

Version **2.0.0** tests the GitHub update process. It has the same features and commands as 1.3.0.

New installations check the [public release folder](https://github.com/Kaydow7/Dragons-gate/tree/main/Discord/dist) on GitHub. If a newer version is available, finish your edits, stop Custom with `.discord off` and run `.discord update`. The editor only downloads the installer when you request an update. It compares the version, size and checksum before asking Mudlet to replace the installed package.

Existing local update settings are preserved. With version 1.3.0 or later, type `.discord update from github` to switch to GitHub. To use a local folder instead, keep `discord-presence.mpackage` and `discord-presence-version.txt` together and enter `.discord update from <folder>` with the full folder path. The update source is saved separately in your profile.

**Upgrading from 1.2.x**

Download the [package](dist/discord-presence.mpackage) and [version file](dist/discord-presence-version.txt) into your configured update folder. Run `.discord update` and then `.discord update from github`.

**Missing command or older XML installation**

Save [install.lua](dist/install.lua), [discord-presence.mpackage](dist/discord-presence.mpackage) and [discord-presence-version.txt](dist/discord-presence-version.txt) together. With a trusted copy of all three files, use the Mudlet command line to run the installer. Substitute the full path on your own computer.

```lua
lua dofile([[/full/path/to/install.lua]])
```

This replaces an existing registered copy and selects the local folder. Run `.discord update from github` if you want online checks. If you installed the old copy as a module, remove it through Module Manager first.

## Privacy

The editor reads the game's Discord status and invite from GMCP. It does not send in-game commands. With GitHub selected, Mudlet requests a small release file over HTTPS when the package loads, on connection, or when the editor or Help opens. Recent checks are cached for ten minutes. GitHub receives ordinary connection information. The updater sends no character details, Discord activity or credentials. Selecting a local folder disables GitHub checks.

## Try the editor

1. Connect to Dragon's Gate and open the editor with `.discord`.
2. Click **Custom** and type your details. Select **Exploring**, **Hunting** or **Crafting** to fill Activity, or type your own.
3. Check **Expanded** to reveal party size and a return countdown. Try resizing the window. The extra fields move below the main fields when they no longer fit side by side. Unchecking Expanded hides the fields and preserves their settings. To disable a feature, clear its own checkbox.
4. Inspect **Activity preview**. **Cancel** discards pending changes. **Apply** asks Mudlet to update Discord. Only previously applied values can be reapplied when the game sends new status data.
5. Click **■ Stop & Clear** to stop custom updates and empty the form immediately. The editor stays open. No Apply click is needed.
6. To resume, choose **Restore Game Values** or **Follow Game** to review the latest game data, then **Apply**. You can also enter new custom values and apply them.

## What Stop & Clear does

The editor cancels queued custom updates and drops both the previous override and any unsaved changes. The game name, Details, Activity, timer, party counts, countdown and every line of Activity preview go blank. Neither mode is selected. Expanded keeps its checkmark if you had it on. Its fields are cleared even when hidden.

**Stopped and cleared** appears below the empty preview. Apply and Cancel are inactive until you start editing or choose a mode. New game data, resizing, changing fonts, closing and reopening the editor leave the form empty. Cancel after an edit returns to the cleared form until a new Apply succeeds. Reloading the package starts a new editor session.

The package asks Mudlet to clear Details, Activity, party size and both timestamps. If Mudlet refuses a field, the status names it and other fields are still cleared where possible. Check your profile's Discord settings and Lua API access, then try the button again. Mudlet can supply default Details text, and the game can send new activity directly to Discord. A blank preview does not guarantee that Discord hides all activity. The editor leaves sharing preferences, the game application ID, invite and artwork alone. It sends no game commands.

## Controls and behavior

| Control | Behavior |
| --- | --- |
| Follow Game / Custom | Editing a field selects Custom. Applied Custom values stay active until stopped, replaced or disconnected, including while the window is closed. |
| Details / Activity | One line each. Use a blank field or at least two characters, up to 128 UTF-8 bytes. Mudlet may supply its own placeholder when Details is blank. |
| Use Game Time | Uses the game start timestamp. After clearing, editing text alone leaves the clock off. Choose this button or Restart to show elapsed time again. |
| Restart | Starts a fresh elapsed clock on Apply. |
| Show party size | Current and Maximum are whole numbers. Maximum must be 1 to 9999 and Current must be from zero through Maximum. This display does not create a group. |
| Show return countdown | Apply starts the selected 1 to 10080 minutes in place of elapsed time. Game updates do not restart it. Apply again after expiry to start another countdown. |
| Open Invite | Opens the game's HTTPS Discord invite in your browser when you click. Only discord.gg links and discord.com/invite links with a simple invite code are accepted. |
| Help / Back to Panel | Opens the resizable guide or returns to the editor with the draft intact. |
| Close | Discards pending changes and stops the display refresh. An applied Custom override continues until stopped or disconnected. |

## Window sizing and keyboard

Both windows open floating and can be resized or docked. The editor reads the active main console's font family, point size and pixel measurements. It checks again while open, including when only Help is visible. Font changes apply without reloading. The profile controls text size. Window width controls wrapping, stacking and the number of columns. Scroll when space is too small for the profile font. The editor keeps input widgets in place during reflow to preserve text and focus.

Tab and Shift+Tab use native TextEdit focus navigation. Clickable labels support keyboard focus when Mudlet's accessible labels preference is enabled. This package does not change profile preferences. You need a Mudlet build with Geyser UserWindow, ScrollBox, TextEdit, native TextEdit Tab handling and getUserWindowSize.

## Commands and removal

| Command | Result |
| --- | --- |
| `.discord` or `.discord show` | Open the main form. |
| `.discord help` | Open the guide directly. |
| `.discord close` | Close both windows. |
| `.discord clear` | Run Stop & Clear without changing which windows are open. |
| `.discord off` | Stop custom reapplication and close. The next game update takes over. |
| `.discord status` | Check the installed version, source and available version. |
| `.discord update from github` | Use the official GitHub release folder. |
| `.discord update from <folder>` | Save a local update location in this profile. |
| `.discord update` | Install a newer release if available. |
| `.discord update force` | Reinstall the same version or install a newer one. |

To restore game values immediately before uninstalling, choose **Follow Game** and **Apply** while connected. Then remove **discord-presence** in Package Manager. Disconnecting ends the custom session. No drafts or character details are written to disk.

## Source and testing

The Lua modules live in `src/`. The editor, Discord service, updater and UI layouts are separate. Module order is defined in `src/manifest.lua`, and the version is set in `src/core/init.lua`.

From the Discord directory, run the following commands with Python 3, LuaJIT, Bash and xmllint. The editor tests use Mudlet's bundled Geyser classes. Set `MUDLET_LUA` to the directory containing `TableUtils.lua` with a trailing slash if you use a different installation.

```sh
python3 tools/build.py
bash tests/run.sh
```

To build a release, increase the version and run `python3 tools/build.py --release`. The builder tests the new files before replacing the previous release. Keep the package, local version file, GitHub release metadata and recovery installer together in one commit. Publish only the current files in `dist/`. The local release history, source ZIP and development XML files are excluded from Git.

For a manual check, open the editor in a test profile and confirm the preview, Help and Stop & Clear behavior. The automated tests simulate downloads, package operations, native controls and Discord delivery.
