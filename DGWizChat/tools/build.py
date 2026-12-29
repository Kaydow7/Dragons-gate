#!/usr/bin/env python3
# ================================================================
# Title: tools/build.py
# Purpose: Build this folder's Mudlet package from src/.
# Author: Kaydow7
# Notes: Usage:  python3 tools/build.py            check only (nothing is written)
#                python3 tools/build.py --release  write the package to dist/
#        src/package.xml is the Mudlet package with a @@src:<file>@@ marker where each
#        script goes. The version comes from the Lua source.
#        Exit codes: 0 success, 1 a problem.
# ================================================================
# [PSEUDO] BEGIN PROGRAM
"""Check and package the Lua files in src/."""
import os
import re
import sys
import zipfile
from xml.dom import minidom
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
DIST = os.path.join(ROOT, "dist")
MARKER = re.compile(r"@@src:([^@]+)@@")
VERSION = re.compile(r'^(?:panel|DGChat)\.version = "([0-9.]+)"', re.M)


def readText(path):
    """Return a UTF-8 text file."""
    with open(path, encoding="utf-8") as file:
        return file.read()


def buildXml():
    """Return (package XML, version, script files used)."""
    template = readText(os.path.join(SRC, "package.xml"))
    files = MARKER.findall(template)
    unlisted = sorted(name for name in os.listdir(SRC)
                      if name.endswith(".lua") and name != "config.lua" and name not in files)
    if unlisted:
        sys.exit("error: not in src/package.xml: " + ", ".join(unlisted))
    version = None
    for name in files:
        match = VERSION.search(readText(os.path.join(SRC, name)))
        version = version or (match and match.group(1))
    if not version:
        sys.exit("error: no version found in src/")
    output = MARKER.sub(lambda match: escape(readText(os.path.join(SRC, match.group(1)))), template)
    output = output.replace("@@version@@", version)
    minidom.parseString(output.encode("utf-8"))  # raises if the package XML is not well formed
    return output, version, files


def main(argv):
    """Build in memory, then write dist/ when asked."""
    # [PSEUDO] BEGIN FUNCTION main
    name = os.path.basename(ROOT)
    xml, version, files = buildXml()
    print(f"{name} {version}: {len(files)} source files OK")
    if "--release" not in argv:
        print("(check only; add --release to build the package)")
        return 0
    os.makedirs(DIST, exist_ok=True)
    configPath = os.path.join(SRC, "config.lua")
    if not os.path.isfile(configPath):
        # [PSEUDO] No config.lua: the package is a single XML file
        output = os.path.join(DIST, name + ".xml")
        with open(output, "w", encoding="utf-8") as file:
            file.write(xml)
    else:
        # [PSEUDO] With config.lua: an .mpackage holding the config, the XML and the images
        output = os.path.join(DIST, name + ".mpackage")
        images = os.path.join(ROOT, "images")
        with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("config.lua", readText(configPath).replace("@@version@@", version))
            archive.writestr(name + ".xml", xml)
            for folder, _, names in sorted(os.walk(images)):
                for fileName in sorted(names):
                    if fileName.endswith(".png"):
                        path = os.path.join(folder, fileName)
                        archive.write(path, os.path.relpath(path, ROOT).replace(os.sep, "/"))
    print("wrote dist/" + os.path.basename(output))
    return 0
    # [PSEUDO] END FUNCTION main


if __name__ == "__main__":
    sys.exit(main(sys.argv))
# [PSEUDO] END PROGRAM
