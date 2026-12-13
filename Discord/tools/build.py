#!/usr/bin/env python3
"""Build the standalone Discord Presence package from Lua sources.

Author: Kc and project contributors
Usage: python3 tools/build.py [--release] [--force]
"""
from pathlib import Path
from argparse import ArgumentParser
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile
from tempfile import TemporaryDirectory
from zlib import adler32
import re
import subprocess
from xml.etree import ElementTree
from xml.sax.saxutils import escape
from shutil import copyfile

# [PSEUDO] BEGIN PROGRAM
root = Path(__file__).resolve().parents[1]
init = (root / "src/core/init.lua").read_text(encoding="utf-8")
version = re.search(r'modules.version = "(\d+\.\d+\.\d+)"', init)[1]
name = re.search(r'modules.packageName = "([a-z-]+)"', init)[1]
sources = re.findall(r'"([\w/]+)"', (root / "src/manifest.lua").read_text(encoding="utf-8"))
archiveName, versionName = name + ".mpackage", name + "-version.txt"
releaseName = name + "-release.txt"
title = "Type .discord to open the editor or .discord help for the guide."
helpFile = root / "src/package-help.md"
description = helpFile.read_text(encoding="utf-8")
if "]]" in description:
    raise ValueError("Package help contains the closing delimiter for a Lua long string.")


def compose(parts):
    """Embed each isolated module with a private, ordered dependency table."""
    chunks = ["local modules = {}"]
    for part in parts:
        source = (root / "src" / (part + ".lua")).read_text(encoding="utf-8")
        key = part.split("/")[-1]
        chunks.append(f"modules.{key} = (function(...)\n{source}\nend)(modules)")
    code = "\n".join(chunks)
    if "]]>" in code:
        raise ValueError("Lua contains a CDATA terminator")
    return code


def build():
    code = compose(sources)
    xml = f'''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE MudletPackage>
<MudletPackage version="1.001">
  <PackageInfo>
    <packageName>{name}</packageName>
    <title>{escape(title)}</title>
    <version>{version}</version>
    <author>Kc and project contributors</author>
    <description>{escape(description)}</description>
  </PackageInfo>
  <ScriptPackage>
    <Script isActive="yes" isFolder="no">
      <name>Discord Presence</name>
      <packageName>{name}</packageName>
      <script><![CDATA[{code}]]></script>
      <eventHandlerList />
    </Script>
  </ScriptPackage>
  <AliasPackage>
    <Alias isActive="yes" isFolder="no">
      <name>Discord Presence window</name>
      <packageName>{name}</packageName>
      <regex>(?i)^\\.discord(?:\\s+(.*))?\\s*$</regex>
      <script>MudletProject.discordPresence.handleCommand(matches[2])</script>
      <command />
    </Alias>
  </AliasPackage>
</MudletPackage>
'''
    ElementTree.fromstring(xml)
    package = root / (name + ".xml")
    package.write_text(xml, encoding="utf-8")
    print("Built", package)
    return package


def number(value):
    if not re.fullmatch(r"\d+\.\d+\.\d+", value):
        raise ValueError(f"Invalid version {value!r}")
    return tuple(map(int, value.split(".")))


def checkArchive(folder):
    current = (folder / versionName).read_text().strip()
    release = folder / releaseName
    if release.exists():
        payload = (folder / archiveName).read_bytes()
        expected = f"{current} {len(payload)} {adler32(payload):08x}"
        if release.read_text().strip() != expected:
            raise ValueError(f"Package size or checksum does not match {release}")
    with ZipFile(folder / archiveName) as archive:
        config = archive.read("config.lua").decode()
        xml = ElementTree.fromstring(archive.read(name + ".xml"))
        if (archive.testzip() or not config.startswith(f"mpackage = [[{name}]]\nversion = [[{current}]]\n")
                or xml.findtext("PackageInfo/version") != current or xml.findtext("PackageInfo/packageName") != name):
            raise ValueError(f"Mismatched package and version in {folder}")
    return current


def previousVersion(folder, force):
    pair = [(folder / f).exists() for f in (archiveName, versionName)]
    if any(pair) and not all(pair):
        raise ValueError(f"Incomplete release in {folder}. Restore the matching pair first.")
    previous = checkArchive(folder) if all(pair) else None
    xml = folder / (name + ".xml")
    if xml.exists():
        old = ElementTree.parse(xml).findtext("PackageInfo/version")
        if previous and old != previous:
            raise ValueError(f"Conflicting XML and package versions in {folder}")
        previous = old
    if previous and (number(previous) > number(version) or (previous == version and not force)):
        raise ValueError(f"Refusing to overwrite v{previous} in {folder}. Increase the version or use --force for the same version.")
    return previous


def publish(stage, destination, previous):
    destination.mkdir(parents=True, exist_ok=True)
    files = [name + ".xml", archiveName, "install.lua", versionName, releaseName]
    if previous:
        history = destination / "releases" / previous
        index = 0
        while history.exists():
            index += 1
            history = destination / "releases" / (previous + "-build" + str(index))
        history.mkdir(parents=True)
        for filename in files:
            if (destination / filename).exists():
                copyfile(destination / filename, history / filename)
    # Commit the GitHub release metadata last, after the package and local marker.
    for filename in files:
        target = destination / filename
        if target.suffix == ".xml" and target.exists():
            copyfile(stage / filename, target)
            continue
        tmp = destination / (filename + ".tmp")
        copyfile(stage / filename, tmp)
        tmp.replace(target)
    checkArchive(destination)


def release(package, targets):
    config = (f"mpackage = [[{name}]]\nversion = [[{version}]]\n"
              f"title = [[{title}]]\nauthor = [[Kc and project contributors]]\n"
              f"description = [[{description}]]\n")
    with TemporaryDirectory() as work:
        stage = Path(work)
        with ZipFile(stage / archiveName, "w", ZIP_DEFLATED) as archive:
            archive.writestr("config.lua", config, compress_type=ZIP_STORED)
            archive.write(package, package.name)
        copyfile(package, stage / package.name)
        (stage / versionName).write_text(version + "\n", encoding="ascii")
        payload = (stage / archiveName).read_bytes()
        (stage / releaseName).write_text(
            f"{version} {len(payload)} {adler32(payload):08x}\n", encoding="ascii")
        (stage / "install.lua").write_text(compose(["core/init", "core/update", "core/install"]), encoding="utf-8")
        checkArchive(stage)
        subprocess.run(["bash", "tests/run.sh", str(stage)], cwd=root, check=True)
        for folder, previous in targets.items():
            publish(stage, folder, previous)
    destination = list(targets)[-1]
    source = destination / f"{name}-{version}-source.zip"
    with ZipFile(source, "w", ZIP_DEFLATED) as archive:
        for path in [root / "README.md", root / "build.py", root / "tools/build.py", package, helpFile,
                     *sorted((root / "src").rglob("*.lua")), *sorted((root / "tests").glob("*.lua")),
                     root / "tests/run.sh", root / "tests/metadata.py"]:
            archive.write(path, "DiscordPresence/" + path.relative_to(root).as_posix())
    print("Released", version, "to", destination)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--release", action="store_true", help="also create the workspace release")
    parser.add_argument("--force", action="store_true", help="archive and replace the same version")
    args = parser.parse_args()
    destinations = [root / "dist"]
    targets = {}
    if args.release:
        targets = {folder: previousVersion(folder, args.force) for folder in destinations}
    xmlFile = build()
    if args.release:
        release(xmlFile, targets)


if __name__ == "__main__":
    main()
# [PSEUDO] END PROGRAM
