# How DGSell updates itself

> The code lives in `src/` and releases are built into `dist/` with `python3 tools/build.py --release`. Where this page says `package/`, read `dist/`; older packages are in `dist/releases/<version>/`.

This document explains how `dgsell update` works and the rules behind it. It also gives the checklist for releasing a new version, and covers the mistakes we've already run into. The code samples are copied from DGSell 0.12.0.

---

## 1. The idea in one picture

```
 update folder (e.g. dgsell and map/dgsell-prototype/dist)
 ├── DGSell.mpackage        <- the package to install
 └── DGSell-version.txt     <- one line: "0.12.0"

 Mudlet (DGSell running, version 0.11.0)
   on load / on connect / on "dgsell"
        │  read DGSell-version.txt
        ▼
   0.12.0 newer than 0.11.0?  ── no ──> nothing to say
        │ yes
        ▼
   "[DGSell] Version 0.12.0 is available (you have 0.11.0). Type dgsell update"
        │  you type / click dgsell update
        ▼
   uninstallPackage("DGSell")  →  installPackage(<folder>/DGSell.mpackage)
        │
        ▼
   new code runs; DGSell-data/ (your lists, keywords, settings) is untouched
```

There's no server and no download. "Publishing" a version just means putting two files in a folder. DGSell reads a small text file there instead of opening the package (a `.mpackage` is a zip, and Mudlet's Lua can't read inside it).

---

## 2. Rules

1. **One version number, edited in one place:** `DGSell.version = "x.y.z"` in `src/core/init.lua`. `tools/build.py --release` copies it into `config.lua` inside the package (what Package Manager shows) and into `dist/DGSell-version.txt` (what the updater compares against).
2. **Versions are numbers separated by dots, compared part by part:** `0.10.0` is newer than `0.9.5`, because 10 > 9. Never compare them as plain text: text comparison puts "0.10.0" *before* "0.9.5".
3. **Always go up.** A new build needs a higher number, or nobody is told about it. `dgsell update force` reinstalls the same version on purpose.
4. **Package and version file always travel together.** Put both in the update folder at the same time. A version file without its package (or the reverse) gives "Can't update".
5. **Keep old packages; don't delete them.** `tools/build.py --release` copies the previous `dist/DGSell.mpackage` into `dist/releases/<version>/` before writing the new one, and refuses to rebuild a version that's already in `dist/` (unless `--force`). That's your rollback.
6. **Saved data never lives in the package folder.** Mudlet unpacks a package into `<profile>/DGSell/` and wipes that folder on uninstall. Everything that must survive an update goes in `<profile>/DGSell-data/`: keywords, no-sell list, refusals, offers, sales and settings.
7. **Never update during a run.** Uninstalling mid-sale would leave items half-moved. `DGSell.update()` refuses while a run is going.
8. **Swap the package after the current click/command has finished.** That's what the `tempTimer(0.1, …)` is for.
9. **Settings that must apply after an update are set in `loadSettings()`, not only in the defaults table.** Mudlet keeps the `DGSell` table in memory across a reinstall, so `if config[key] == nil then …` defaults don't run again.
10. **The update folder is a folder.** Store the folder only. Strip quotes and a trailing `DGSell.mpackage` / `DGSell-version.txt` when the user types a path.
11. **Tell the user once per session per version.** Repeating the notice on every redraw is noise. `dgsell help` is the exception and always shows it.
12. **Before building, check nobody else changed the code.** If the folder already holds a version you didn't build (this happened with 0.9.1–0.9.5), merge your changes onto it. Never overwrite it.

---

## 3. The parts, with the real code

### 3.1 The build writes the package *and* the version file

`tools/build_dgsell.py`, from `main()`:

```python
NAME, VERSION = "DGSell", "0.12.0"          # rule 1: bump this together with DGSell.version

config = (f"mpackage = [[{NAME}]]\n...version = [[{VERSION}]]\ncreated = \"{created}\"\n")
open(os.path.join(folder, "config.lua"), "w", encoding="utf-8").write(config)

packagePath = os.path.join(os.path.dirname(os.path.abspath(folder)), "DGSell.mpackage")
with zipfile.ZipFile(packagePath, "w", zipfile.ZIP_DEFLATED) as archive:
    for fileName in ["config.lua", "DGSell.xml"] + DATA_FILES:
        archive.write(os.path.join(folder, fileName), fileName)

# [PSEUDO] The version file "dgsell update" compares against, next to the package
versionPath = os.path.join(os.path.dirname(packagePath), "DGSell-version.txt")
open(versionPath, "w", encoding="utf-8").write(VERSION + "\n")
```

### 3.2 Where updates come from

A saved choice (`dgsell update from <folder>`, kept in `DGSell-data/settings.json`) wins. Otherwise the default is `DGSell-update` in the player's own Mudlet profile (0.16.0). Shared code holds no personal paths.

```lua
local function updateFolder()
    if DGSell.state.updateSource then return DGSell.state.updateSource end
    -- [PSEUDO] Default: DGSell-update in this Mudlet profile, next to DGSell-data (made when first needed)
    local folderPath = getMudletHomeDir() .. "/DGSell-update"
    if lfs and lfs.attributes and not lfs.attributes(folderPath) and lfs.mkdir then lfs.mkdir(folderPath) end
    return folderPath
end
```

When you share DGSell, other players won't have these paths. They set their own folder once with `dgsell update from <folder>`.

### 3.3 Comparing versions (rule 2)

```lua
--- True when version a ("0.10.0") is newer than version b ("0.9.2").
local function isNewerVersion(a, b)
    local partsA, partsB = {}, {}
    for number in string.gmatch(tostring(a), "%d+") do partsA[#partsA + 1] = tonumber(number) end
    for number in string.gmatch(tostring(b), "%d+") do partsB[#partsB + 1] = tonumber(number) end
    for index = 1, math.max(#partsA, #partsB) do
        local first, second = partsA[index] or 0, partsB[index] or 0
        if first ~= second then return first > second end
    end
    return false
end
```

### 3.4 Reading the version file

```lua
local function checkForUpdate()
    local folder = updateFolder()
    if not folder then return nil, "no update folder for this computer (set one with: dgsell update from <folder>)" end
    local handle = io.open(folder .. "/DGSell-version.txt", "r")
    if not handle then return nil, "can't read " .. folder .. "/DGSell-version.txt" end
    local versionText = trim(handle:read("*l") or "")
    handle:close()
    if not string.match(versionText, "^%d+%.%d+") then return nil, "DGSell-version.txt doesn't hold a version number" end
    DGSell.state.availableVersion = isNewerVersion(versionText, DGSell.version) and versionText or false
    return versionText, nil
end
```

Every problem comes back as a sentence the user can act on, never as a Lua error.

### 3.5 When it checks, and telling you once (rule 11)

```lua
local function noticeUpdate(isAlways)
    checkForUpdate()
    local newer = DGSell.state.availableVersion
    if not newer or (DGSell.state.notifiedVersion == newer and not isAlways) then return end
    DGSell.state.notifiedVersion = newer
    cecho(string.format("<orange>[DGSell]<reset> <yellow>Version %s is available (you have %s). Type<reset> ", newer, DGSell.version))
    cechoLink("<cyan>dgsell update<reset>", function() DGSell.update() end, "Install DGSell " .. newer, true)
    echo("\n")
end
```

It's called from three places:

```lua
-- in DGSell.start(): 3 s after the package loads, and 5 s after each connect
DGSell.connectHandler = registerAnonymousEventHandler("sysConnectionEvent", function()
    tempTimer(5, function() noticeUpdate(false) end)
end)
tempTimer(3, function() noticeUpdate(false) end)

-- in DGSell.handleCommand(): "dgsell" (once per session) and "dgsell help" (always)
noticeUpdate(false)   -- opening the window
noticeUpdate(true)    -- after the help text
```

The window's top line also shows **[Update to x.y.z]** in yellow, only when one is waiting.

### 3.6 Installing (rules 7 and 8)

```lua
function DGSell.update(isForced)
    if DGSell.state.run then return say("Wait for the run to finish (or 'dgsell stop') before updating.") end
    local available, problem = checkForUpdate()
    if not available then return say("Can't update: " .. problem .. ".") end
    if not DGSell.state.availableVersion and not isForced then
        return say(string.format("You have the latest version (%s). 'dgsell update force' reinstalls it anyway.", DGSell.version))
    end
    local packagePath = updateFolder() .. "/DGSell.mpackage"
    local probe = io.open(packagePath, "r")
    if not probe then return say("Can't update: " .. packagePath .. " isn't there.") end
    probe:close()
    say(string.format("Updating %s -> %s from %s ...", DGSell.version, available, packagePath))
    -- [PSEUDO] Let this click/alias finish first, then swap the package
    tempTimer(0.1, function()
        local isRemoved, removeError = pcall(uninstallPackage, DGSell.packageName)
        if not isRemoved then return say("Update failed while removing the old package: " .. tostring(removeError)) end
        local isInstalled, installResult = pcall(installPackage, packagePath)
        if not isInstalled or installResult == false then
            return say("Update failed while installing: " .. tostring(installResult) .. ". Install " .. packagePath .. " by hand.")
        end
        say("Updated to " .. tostring(DGSell.version) .. ".")   -- the NEW code has already set DGSell.version
        DGSell.state.availableVersion, DGSell.state.notifiedVersion = false, false
        DGSell.render()
    end)
end
```

Why this works even though the code removes itself: the function is already in memory when `uninstallPackage` runs, so it carries on and installs the new package. Installing runs the new script, which redefines `DGSell.update`, `DGSell.version` and the rest. The old package's `sysUninstallPackage` handler stops any run and removes its triggers. The new `DGSell.start()` creates fresh ones.

### 3.7 A forgiving "update from" (rule 10)

```lua
option = string.gsub(trim(option), "^[\"']", "")                -- leading quote
option = string.gsub(option, "[\"']$", "")                      -- trailing quote
option = string.gsub(option, "[/\\]DGSell%.mpackage$", "")      -- a path to the package
option = string.gsub(option, "[/\\]DGSell%-version%.txt$", "")   -- a path to the version file
option = string.gsub(option, "[/\\]+$", "")                     -- trailing slash
DGSell.state.updateSource = trim(option)
saveSettings()
```

This came from a real mistake. `dgsell update from "…/package/DGSell.mpackage"` was saved as-is, and DGSell then looked for `…/DGSell.mpackage"/DGSell-version.txt`.

### 3.8 Settings that survive an update (rules 6 and 9)

```lua
local function loadSettings()
    -- [PSEUDO] Defaults for the switches saved below (a saved value replaces them)
    DGSell.config.isBagSellAllowed, DGSell.state.isGagOn = true, true
    ...
    for key, value in pairs(readJson("settings.json") or {}) do applySetting(key, value) end
end
```

`dataFolder()` is `getMudletHomeDir() .. "/DGSell-data"`, outside the package folder, so uninstalling never touches it.

---

## 4. Releasing a new version: checklist

1. **Check the folder first.** Read `package/DGSell-version.txt`. If it's newer than the code you're editing, someone else built a version. Get their `DGSell.lua` and add your changes to it (rule 12).
2. **Bump the number** in both places: `DGSell.version` in `DGSell.lua` and `VERSION` in `tools/build_dgsell.py`.
3. **Note what changed:** add a line to the header notes in `DGSell.lua` and a "New in x.y.z" section to `README.md`.
4. **Test:**
   - `python3 tools/lua51_check.py package/DGSell/DGSell.lua`: syntax, plus no new globals (watch for functions used before they're defined; give them a forward `local` declaration);
   - run the replay tests: `texlua tests/test_dgsell_*.lua tests/mudlet_mock.lua package/DGSell/DGSell.lua`;
   - fix any test fixture that uses a pretend "newer" version which is now the current one.
5. **Keep the old one:** move `package/DGSell.mpackage` to `package/_old-<old version>/`.
6. **Build:** `python3 tools/build_dgsell.py package/DGSell`. This writes `DGSell.xml`, `config.lua`, `DGSell.mpackage` and `DGSell-version.txt`. Then run `xmllint --noout package/DGSell/DGSell.xml`.
7. **Check the result:** `DGSell-version.txt` shows the new number, and `unzip -p package/DGSell.mpackage config.lua` shows the same `version`.
8. **In Mudlet:** within a few seconds (or on `dgsell`) you'll see "Version x.y.z is available". Type `dgsell update`, then `dgsell status` should start with `vx.y.z`.

---

## 5. Problems we hit, and the fix for each

| What happened | Why | Fix / rule |
|---|---|---|
| Mac kept showing 0.2 after installing a new package | It was installed from an old copy in another folder (`Mudlet/Scripts/DG Sales/...`) | Install only from the update folder; `dgsell update` does this for you |
| "package DGSell is already installed", but Package Manager doesn't list it | Half-installed: Mudlet listed the package, but its script wasn't running | `lua uninstallPackage("DGSell")`, delete `<profile>/DGSell/` (not `DGSell-data`), restart, install |
| getDB installed as `getDB-1.10.112` | For `.xml` packages, Mudlet names the package after the **file** | Install from a file named after the package (`getDB.xml`), so its own `uninstallPackage("getDB")` finds it |
| "Can't update: can't read …/DGSell.mpackage"/DGSell-version.txt" | `update from` was given a quoted path to the package | Section 3.7 |
| The version file said 0.9.5, which this session never built | Another session had built 0.9.1–0.9.5 in the same folder | Rule 12: merged 0.10.0 onto 0.9.5 instead of replacing it |
| A changed default didn't apply after updating | The `DGSell` table stays in memory across a reinstall, so `== nil` defaults never ran | Rule 9: defaults set in `loadSettings()` |
| The update fixture said "0.9.0 is newer" once 0.9.0 was current | The test used a real future version number | Test fixtures use a version that will never be reached (`9.9.9`) |

---

## 6. Using this for another package

Copy section 3 and change four things:

1. **Names:** `DGSell` → your namespace and package name (e.g. `DGMapper`), and the version file name (`DGMapper-version.txt`).
2. **Default folders:** in `defaultUpdateFolders`, use your package's folder.
3. **Data folder:** saved data goes in `getMudletHomeDir() .. "/<Name>-data"`, never in the package folder.
4. **Build script:** it writes `<Name>-version.txt` next to the `.mpackage`, from the same `VERSION`.

Keep the rules: numeric version compare, no update during work, swap in a `tempTimer`, tell the user once per session.
