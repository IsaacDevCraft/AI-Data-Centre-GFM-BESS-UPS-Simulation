"""Report nearby component symbols in an embedded PLECS schematic."""
from __future__ import annotations

import base64
import math
import re
import sys
import zlib
import zipfile
from pathlib import Path


def components(schematic: str):
    blocks = re.findall(r"    Component \{(.*?)\n    \}", schematic, re.S)
    result = []
    for block in blocks:
        name = re.search(r'^\s*Name\s+"([^"\n]+)"', block, re.M)
        kind = re.search(r'^\s*Type\s+(\S+)', block, re.M)
        pos = re.search(r'^\s*Position\s+\[(-?\d+)\s*,\s*(-?\d+)\]', block, re.M)
        if name and kind and pos:
            result.append((name.group(1), kind.group(1), int(pos.group(1)), int(pos.group(2))))
    return result


def main(path: Path) -> None:
    with zipfile.ZipFile(str(path), "r") as archive:
        root = archive.read("simulink/systems/system_root.xml")
    match = re.search(rb'<MaskParameter Name="PLECSData"[^>]*>.*?<Value>([A-Za-z0-9/+=]+)</Value>', root, re.S)
    if not match:
        raise SystemExit("PLECSData mask missing")
    schematic = zlib.decompress(base64.b64decode(match.group(1))[4:]).decode("utf-8")
    parts = components(schematic)
    target = [item for item in parts if "Campus rectifier" in item[0]]
    print("Revision:", path.name)
    print("Rectifier branch positions:")
    for item in target:
        print("  %-58s type=%-12s x=%4d y=%4d" % item)
    print("Nearby component centers (<45 coordinate units):")
    for idx, a in enumerate(parts):
        for b in parts[idx+1:]:
            distance = math.hypot(a[2]-b[2], a[3]-b[3])
            if distance < 45:
                print("  %.1f  %s (%s) <-> %s (%s)" % (distance, a[0], a[1], b[0], b[1]))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("usage: inspect_component_geometry.py model.slx")
    main(Path(sys.argv[1]))
