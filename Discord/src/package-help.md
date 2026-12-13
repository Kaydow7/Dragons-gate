# Discord Presence

Preview and customize the Dragon's Gate activity shown on your Discord profile.
Type commands in Mudlet's command line, including the leading dot.

```
> .discord         -- Open the editor
> .discord help    -- Open the help window
> .discord status  -- Check the version and update source
```

## Set your activity

**Follow Game** uses the latest activity from Dragon's Gate. Choose **Custom**
to enter your own details and activity, or pick Exploring, Hunting or Crafting.
Check **Expanded** to add a party size or a return countdown. The countdown
replaces the elapsed timer.

Review **Activity preview**, then click **Apply**. **Cancel** discards pending
edits. To return to the game's activity, choose **Restore Game Values** and
click **Apply**.

## Stop or close

```
> .discord clear  -- Stop updates and clear the editor
> .discord off    -- Stop custom updates and close
> .discord close  -- Close and keep applied activity
> .discord show   -- Reopen the editor
```

**Stop & Clear** empties the preview and all fields, including hidden ones.
The editor stays open. Mudlet may still show default text or new game activity
on Discord. If changes do not appear, check the profile's Discord settings and
Lua API access.

## Updates

```
> .discord update                -- Install a newer version
> .discord update from github    -- Use the public release
> .discord update from <folder>  -- Use local files
> .discord update force          -- Reinstall or upgrade
```

New installs check Kaydow7/Dragons-gate on GitHub. You decide when to install.
For offline updates, replace `<folder>` with the folder containing
`discord-presence.mpackage` and `discord-presence-version.txt`.
Finish editing and stop Custom before updating.
