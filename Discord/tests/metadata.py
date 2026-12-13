"""Verify the Package Manager text in the generated archive and XML."""
from pathlib import Path
import re
import subprocess
import sys
from xml.etree import ElementTree
from zipfile import ZipFile

folder = Path(sys.argv[1])
with ZipFile(folder / "discord-presence.mpackage") as archive:
    config = archive.read("config.lua")
    info = ElementTree.fromstring(archive.read("discord-presence.xml")).find("PackageInfo")

# Read the long strings the same way a Lua 5.1 configuration loader does.
loader = """
local metadata = {}
setfenv(assert(loadstring(io.read("*a"))), metadata)()
io.write(metadata.title, "\\n", metadata.description)
"""
output = subprocess.check_output(["luajit", "-e", loader], input=config).decode("utf-8")
title, body = output.split("\n", 1)
assert title == info.findtext("title") and ".discord " in title and ".discord help" in title
assert body == info.findtext("description") == Path("src/package-help.md").read_text(encoding="utf-8")
assert body.startswith("# Discord Presence\n") and body.count("```") % 2 == 0
commands = re.findall(r"^> (\.discord.*?) +-- .+$", body, re.MULTILINE)
rows = Path("README.md").read_text(encoding="utf-8").splitlines()
expected = [command for row in rows if row.startswith("| `.discord")
            for command in re.findall(r"`(\.discord[^`]*)`", row.split("|")[1])]
assert commands[:2] == [".discord", ".discord help"]
assert sorted(commands) == sorted(expected)
print(f"== Package Manager summary and {len(commands)} commands: 0 failed")
