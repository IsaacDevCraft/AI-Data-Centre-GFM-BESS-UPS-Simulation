"""Print C-script state declarations from an SLX PLECSData mask for diagnostics."""
from __future__ import annotations

import base64
import re
import sys
import zlib
import zipfile
from pathlib import Path


def main(path: Path) -> None:
    with zipfile.ZipFile(str(path), "r") as archive:
        root = archive.read("simulink/systems/system_root.xml")
    mask = re.search(rb'<MaskParameter Name="PLECSData"[^>]*>.*?<Value>([A-Za-z0-9/+=]+)</Value>', root, re.S)
    if not mask:
        raise SystemExit("PLECSData mask missing")
    schematic = zlib.decompress(base64.b64decode(mask.group(1))[4:]).decode("utf-8")
    for block in re.findall(r"    Component \{(.*?)\n    \}", schematic, re.S):
        if not re.search(r'^\s*Type\s+CScript\s*$', block, re.M):
            continue
        name = re.search(r'^\s*Name\s+"([^"\n]+)"', block, re.M)
        states = re.search(r'Variable\s+"NumDiscStates"\s*\n\s*Value\s+"([^"]+)"', block)
        start = re.search(r'Variable\s+"StartFcn"\s*\n\s*Value\s+"(.*?)(?:"\s*\n\s*Show)', block, re.S)
        print("COMPONENT:", name.group(1) if name else "?")
        print("NumDiscStates:", states.group(1) if states else "missing")
        declarations = re.search(r'Variable\s+"Declarations"\s*\n\s*Value\s+"(.*?)(?:"\s*\n\s*Show)', block, re.S)
        if declarations:
            print("Declarations:")
            print(declarations.group(1).replace('""', '"'))
        if start:
            print("StartFcn:")
            print(start.group(1).replace('""', '"'))
        else:
            print("StartFcn unavailable in parsed block")
        print()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("usage: inspect_plecs_cscript.py model.slx")
    main(Path(sys.argv[1]))
