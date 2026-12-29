#!/usr/bin/env python3
# ================================================================
# Title: tools/build.py (Pathfinder)
# Purpose: Check the source files, and on --release build the Mudlet package from them.
# Author: Kaydow7
# Notes: Usage:  python3 tools/build.py            check only (nothing is written)
#                python3 tools/build.py --release  write dist/Pathfinder.mpackage and dist/Pathfinder-version.txt
#                python3 tools/build.py --release --force   rebuild a version that was already released
#        The package holds one Mudlet script item per source file, in src/manifest.lua order, plus the
#        "/walk" alias. The version comes from Pathfinder.version in src/core/init.lua. Before a new release,
#        the previous dist/Pathfinder.mpackage is kept in dist/releases/<version>/.
#        Exit codes: 0 success, 1 a problem (missing file, unreadable version, release already built).
# ================================================================
# [PSEUDO] BEGIN PROGRAM
"""Check and package Pathfinder from src/."""
import os
import re
import shutil
import sys
import zipfile
from datetime import datetime, timezone
from xml.sax.saxutils import escape

NAME = "Pathfinder"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
DIST = os.path.join(ROOT, "dist")
ALIAS_PATTERN = r"^/walk(?:\s+(.*))?$"
ALIAS_SCRIPT = "Pathfinder.handleCommand(matches[2])"
DESCRIPTION = ("Walk to a room with Mudlet's own map and pathfinder, and keep room shortcuts. Commands: "
               "/walk <room number|shortcut|room name> walks there; /walk stop; /walk live on|off (dry-run every load: "
               "routes are only printed until live); /walk limit on|off (step limit, on every load); "
               "/walk mark <name> [room]; /walk unmark <name>; /walk rename <old> <new>; /walk list; /walk here; "
               "/walk gui (window: Shortcuts and Walking pages); /walk help. Needs a Mudlet map with the rooms and "
               "GMCP Room.Info. Saved in Pathfinder-data/. Standalone: works with or without DGMapper.")


def readManifest():
    """Return the source files listed in src/manifest.lua, in load order."""
    text = open(os.path.join(SRC, "manifest.lua"), encoding="utf-8").read()
    body = text[text.index("return"):]
    return re.findall(r'"([^"]+\.lua)"', body)


def readVersion():
    """Return Pathfinder.version from src/core/init.lua, or None."""
    text = open(os.path.join(SRC, "core", "init.lua"), encoding="utf-8").read()
    match = re.search(r'^Pathfinder\.version = "([0-9.]+)"', text, re.M)
    return match.group(1) if match else None


def scriptItem(relativePath, source):
    """One Mudlet script item for one source file."""
    return f"""            <Script isActive="yes" isFolder="no">
                <name>{escape(relativePath)}</name>
                <packageName></packageName>
                <script>{escape(source)}</script>
                <eventHandlerList />
            </Script>
"""


def buildXml(files):
    """Package XML: a script group with one item per source file, and the /walk alias."""
    scripts = "".join(scriptItem(path, open(os.path.join(SRC, path), encoding="utf-8").read()) for path in files)
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE MudletPackage>
<MudletPackage version="1.001">
    <ScriptPackage>
        <ScriptGroup isActive="yes" isFolder="yes">
            <name>{NAME}</name>
            <packageName></packageName>
            <script></script>
            <eventHandlerList />
{scripts}        </ScriptGroup>
    </ScriptPackage>
    <AliasPackage>
        <AliasGroup isActive="yes" isFolder="yes">
            <name>{NAME}</name>
            <script></script>
            <command></command>
            <packageName></packageName>
            <regex></regex>
            <Alias isActive="yes" isFolder="no">
                <name>/walk</name>
                <script>{escape(ALIAS_SCRIPT)}</script>
                <command></command>
                <packageName></packageName>
                <regex>{escape(ALIAS_PATTERN)}</regex>
            </Alias>
        </AliasGroup>
    </AliasPackage>
</MudletPackage>
"""


def releasedVersion():
    """The version of dist/Pathfinder.mpackage now, or None."""
    path = os.path.join(DIST, "Pathfinder-version.txt")
    return open(path, encoding="utf-8").read().strip() if os.path.isfile(path) else None


def release(files, version, isForced):
    """Write dist/Pathfinder.mpackage and dist/Pathfinder-version.txt, keeping the previous release."""
    # [PSEUDO] BEGIN FUNCTION release
    previous = releasedVersion()
    if previous == version and not isForced:
        print(f"error: {version} is already in dist/. Change Pathfinder.version, or use --force to rebuild it.")
        return 1
    os.makedirs(DIST, exist_ok=True)
    if previous and previous != version:
        keep = os.path.join(DIST, "releases", previous)
        os.makedirs(keep, exist_ok=True)
        shutil.copy2(os.path.join(DIST, "Pathfinder.mpackage"), os.path.join(keep, f"Pathfinder-{previous}.mpackage"))
        shutil.copy2(os.path.join(DIST, "Pathfinder-version.txt"), os.path.join(keep, "Pathfinder-version.txt"))
        print(f"kept {previous} in dist/releases/{previous}/")
    created = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S+00:00")
    config = (f"mpackage = [[{NAME}]]\nauthor = [[Kaydow7]]\ntitle = [[Pathfinder: /walk with Mudlet's map]]\n"
              f"description = [[{DESCRIPTION}]]\nversion = [[{version}]]\ncreated = \"{created}\"\n")
    packagePath = os.path.join(DIST, "Pathfinder.mpackage")
    with zipfile.ZipFile(packagePath, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("config.lua", config)
        archive.writestr("Pathfinder.xml", buildXml(files))
    # [PSEUDO] The version file, next to the package
    open(os.path.join(DIST, "Pathfinder-version.txt"), "w", encoding="utf-8").write(version + "\n")
    print(f"wrote dist/Pathfinder.mpackage and dist/Pathfinder-version.txt ({version}, {len(files)} source files)")
    return 0
    # [PSEUDO] END FUNCTION release


def main(argv):
    """Check src/, then release when asked."""
    # [PSEUDO] BEGIN FUNCTION main
    files = readManifest()
    missing = [path for path in files if not os.path.isfile(os.path.join(SRC, path))]
    listed = set(files)
    unlisted = []
    for folder, _, names in os.walk(SRC):
        for fileName in names:
            path = os.path.relpath(os.path.join(folder, fileName), SRC).replace(os.sep, "/")
            if fileName.endswith(".lua") and path != "manifest.lua" and path not in listed:
                unlisted.append(path)
    version = readVersion()
    if missing or not version:
        print("error:", "missing " + ", ".join(missing) if missing else "no Pathfinder.version in src/core/init.lua")
        return 1
    if unlisted:
        print("warning: not in src/manifest.lua, so never loaded:", ", ".join(sorted(unlisted)))
    print(f"Pathfinder {version}: {len(files)} source files OK")
    if "--release" in argv:
        return release(files, version, "--force" in argv)
    print("(check only; add --release to build the package)")
    return 0
    # [PSEUDO] END FUNCTION main


if __name__ == "__main__":
    sys.exit(main(sys.argv))
# [PSEUDO] END PROGRAM
