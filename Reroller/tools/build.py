#!/usr/bin/env python3
# ================================================================
# Title: tools/build.py (Reroller)
# Purpose: Check the source files, and on --release build the Mudlet package from them.
# Author: Kaydow7, Dragon's Gate Mudlet project
# Notes: Usage:  python3 tools/build.py            check only (nothing is written)
#                python3 tools/build.py --release  write dist/Reroller.mpackage and dist/Reroller-version.txt
#                Each version is immutable. Raise the version before the next release.
#        The package holds one Mudlet script item per source file, in src/manifest.lua order, plus the
#        "/rr" alias. The version comes from Reroller.version in src/core/init.lua. Before a new release,
#        the previous dist/Reroller.mpackage is kept in dist/releases/<version>/.
#        Exit codes: 0 success, 1 a problem (missing file, unreadable version, release already built).
# ================================================================
# [PSEUDO] BEGIN PROGRAM
"""Check and package Reroller from src/."""
import os
import re
from pathlib import Path
import subprocess
from xml.etree import ElementTree
import sys
import zipfile
from datetime import datetime, timezone
from xml.sax.saxutils import escape

NAME = "Reroller"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
DIST = os.path.join(ROOT, "dist")
ALIAS_PATTERN = r"^/rr(?:\s+(.*))?$"
ALIAS_SCRIPT = "Reroller.handleCommand(matches[2])"
DESCRIPTION = ("Automatically reroll Dragon's Gate character stats until your minimum ratings are met. "
               "Open /rr at the stat roll screen, set each of the 11 minimums from 1 to 9, "
               "then choose Start rerolling. Use /rr stop to cancel or /rr help for controls. "
               "Standalone package. Use Mudlet 4.10 or newer for the input fields.")


def readManifest():
    """Return the source files listed in src/manifest.lua, in load order."""
    text = open(os.path.join(SRC, "manifest.lua"), encoding="utf-8").read()
    body = text[text.index("return"):]
    return re.findall(r'"([^"]+\.lua)"', body)


def readVersion():
    """Return Reroller.version from src/core/init.lua, or None."""
    text = open(os.path.join(SRC, "core", "init.lua"), encoding="utf-8").read()
    match = re.search(r'^Reroller\.version = "([0-9.]+)"', text, re.M)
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
    """Package XML: a script group with one item per source file, and the /rr alias."""
    scripts = "".join(scriptItem(path, open(os.path.join(SRC, path), encoding="utf-8").read()) for path in files)
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE MudletPackage>
<MudletPackage version="1.001">
    <PackageInfo>
        <packageName>{NAME}</packageName>
        <title>Reroller</title>
        <version>{readVersion()}</version>
        <author>Kaydow7</author>
        <description>{escape(DESCRIPTION)}</description>
    </PackageInfo>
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
                <name>/rr</name>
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
    """The version of dist/Reroller.mpackage now, or None."""
    path = os.path.join(DIST, "Reroller-version.txt")
    return open(path, encoding="utf-8").read().strip() if os.path.isfile(path) else None


def release(files, version):
    """Write matching current and versioned packages for local updates."""
    previous = releasedVersion()
    def parts(value):
        return tuple(map(int, value.split(".")))
    if previous and parts(version) <= parts(previous):
        sys.exit("Raise the version before releasing again.")
    folder = Path(DIST)
    archiveDir = folder / "releases" / version
    if archiveDir.exists():
        sys.exit("This release already exists.")
    xml = buildXml(files)
    ElementTree.fromstring(xml)
    created = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S+00:00")
    config = (f"mpackage = [[{NAME}]]\nauthor = [[Kaydow7]]\ntitle = [[Reroller]]\n"
              f"description = [[{DESCRIPTION}]]\nversion = [[{version}]]\ncreated = \"{created}\"\n")
    archiveDir.mkdir(parents=True)
    package = archiveDir / "Reroller.mpackage"
    with zipfile.ZipFile(package, "x") as archive:
        # [PSEUDO] Store the metadata first so the local updater can check it without extracting Lua.
        archive.writestr("config.lua", config, zipfile.ZIP_STORED)
        archive.writestr("Reroller.xml", xml, zipfile.ZIP_DEFLATED)
    (archiveDir / "Reroller-version.txt").write_text(version + "\n", encoding="utf-8")
    for item in (package, archiveDir / "Reroller-version.txt"):
        pending = folder / (item.name + ".tmp")
        pending.write_bytes(item.read_bytes())
        pending.replace(folder / item.name)
    print(f"Built {package.name} {version} and its release archive.")
    return 0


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
        print("error:", "missing " + ", ".join(missing) if missing else "no Reroller.version in src/core/init.lua")
        return 1
    if unlisted:
        sys.exit("Unlisted sources: " + ", ".join(unlisted))
    if len(set(files)) != len(files) or not re.fullmatch(r"\d+\.\d+\.\d+", version):
        sys.exit("Invalid manifest or version")
    for item in ["manifest.lua"] + files:
        subprocess.run(["luajit", "-e", "assert(loadfile(os.getenv('LUA_SOURCE')))"],
                       env=dict(os.environ, LUA_SOURCE=os.path.join(SRC, item)), check=True)
    ElementTree.fromstring(buildXml(files))
    print(f"Reroller {version}: {len(files)} source files OK")
    if "--release" in argv:
        subprocess.run(["bash", "tests/run.sh"], cwd=ROOT, check=True)
        return release(files, version)
    print("(check only; add --release to build the package)")
    return 0
    # [PSEUDO] END FUNCTION main


if __name__ == "__main__":
    sys.exit(main(sys.argv))
# [PSEUDO] END PROGRAM
