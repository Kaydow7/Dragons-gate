"""Verify the actual Reroller archive, metadata, source order and entry points offline."""
from pathlib import Path
from tempfile import TemporaryDirectory
from xml.etree import ElementTree
from zipfile import ZipFile
import re
import subprocess

root = Path(__file__).resolve().parents[1]
dist = root / "dist"
version = (dist / "Reroller-version.txt").read_text().strip()
package = dist / "Reroller.mpackage"
assert package.read_bytes() == (dist / "releases" / version / package.name).read_bytes()
with ZipFile(package) as archive:
    assert archive.testzip() is None and sorted(archive.namelist()) == ["Reroller.xml", "config.lua"]
    config = archive.read("config.lua").decode()
    xml = ElementTree.fromstring(archive.read("Reroller.xml"))
info = xml.find("PackageInfo")
for key, expected in {"packageName": "Reroller", "version": version, "title": "Reroller", "author": "Kaydow7",
                      "description": info.findtext("description")}.items():
    assert expected and info.findtext(key) == expected
    field = "mpackage" if key == "packageName" else key
    assert f"{field} = [[{expected}]]" in config
public = config + (root / "README.md").read_text() + (root / "CHANGELOG.md").read_text()
assert not re.search(r"rr3|deit(y|ies)|surprise me|first name|last name|continue character|use at your own risk", public, re.I)
scripts = xml.findall(".//ScriptGroup/Script")
paths = re.findall(r'"([^"]+\.lua)"', (root / "src/manifest.lua").read_text())
assert paths == [item.findtext("name") for item in scripts]
assert all(item.findtext("script") == (root / "src" / path).read_text() for item, path in zip(scripts, paths))
alias, = xml.findall(".//AliasGroup/Alias")
assert alias.findtext("name") == "/rr"
with TemporaryDirectory() as temp:
    stage = Path(temp)
    (stage / "config.lua").write_text(config)
    for item, path in zip(scripts, paths):
        (stage / path).parent.mkdir(parents=True, exist_ok=True)
        (stage / path).write_text(item.findtext("script"))
    (stage / "manifest.lua").write_bytes((root / "src/manifest.lua").read_bytes())
    (stage / "alias.lua").write_text(alias.findtext("script"))
    (stage / "smoke.lua").write_text(r"""
local folder, regex, root = arg[1], arg[2], arg[3]
dofile("tests/mudlet_mock.lua")
dofile(folder.."/config.lua")
Mock.loadScript(folder.."/manifest.lua")
assert(mpackage=="Reroller" and version==Reroller.version and author=="Kaydow7")
tempAlias(regex, assert(loadfile(folder.."/alias.lua")))
assert(Mock.command("/rr") and #Reroller._p.gui.fields==11)
assert(Mock.command("/rr version") and Mock.echoed[#Mock.echoed]:find(version,1,true))
Reroller.config.updateDir=root.."/dist"
assert(Mock.command("/rr update check") and Mock.echoed[#Mock.echoed]:find("Already current"))
assert(Mock.command("/rr start") and Mock.sent[1]=="reroll")
assert(Mock.command("/rr stop") and not next(Mock.triggers))
assert(Mock.command(".rr3 dev") and #Reroller._p.gui.fields==13)
""")
    subprocess.run(["luajit", str(stage/"smoke.lua"), temp, alias.findtext("regex"), str(root)], cwd=root, check=True)
    subprocess.run(["bash", "tests/run.sh", str(stage/"manifest.lua")], cwd=root, check=True)
print("== Archive, metadata, public documentation, packaged aliases and local release check passed")
