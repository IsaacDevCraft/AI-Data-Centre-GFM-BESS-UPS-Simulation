"""Build an r8 geometry diagnostic from r7 without changing its electrical model.

Only PLECS component positions and the schematic viewport are scaled. This
revision tests whether the r3-r7 StartFcn overlap error is caused by drawing
clearance. r7 remains untouched and is still the accepted evidence candidate.
"""
from __future__ import annotations

import argparse
import base64
import importlib.util
import json
import re
import struct
import zlib
import zipfile
from pathlib import Path


HERE = Path(__file__).resolve().parent
VERSION_ROOT = HERE.parent
R7_BUILDER = HERE / "build_coupled_campus_r7.py"
MASK = re.compile(
    rb'(<MaskParameter Name="PLECSData"[^>]*>.*?<Value>)([A-Za-z0-9/+=]+)(</Value>)', re.S
)
POSITION = re.compile(r"(^\s*Position\s+\[)(-?\d+)\s*,\s*(-?\d+)(\].*$)", re.M)


def load_r7_builder():
    spec = importlib.util.spec_from_file_location("phase32_r7_builder", R7_BUILDER)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Cannot load preserved r7 builder: {R7_BUILDER}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def scale_geometry(path: Path, factor: int = 3) -> int:
    """Scale every component position and the viewport; return position count."""
    temporary = path.with_suffix(".slx.part")
    with zipfile.ZipFile(path, "r") as source:
        root = source.read("simulink/systems/system_root.xml")
        match = MASK.search(root)
        if not match:
            raise RuntimeError("PLECSData mask not found")
        text = zlib.decompress(base64.b64decode(match.group(2))[4:]).decode("utf-8")
        text, count = POSITION.subn(
            lambda m: f"{m.group(1)}{int(m.group(2))*factor}, {int(m.group(3))*factor}{m.group(4)}",
            text,
        )
        if count < 100:
            raise RuntimeError(f"Expected a full schematic, scaled only {count} positions")
        old_box = "Location      [0, 30; 4200, 1950]"
        if text.count(old_box) != 1:
            raise RuntimeError("Unexpected r7 schematic viewport")
        text = text.replace(old_box, "Location      [0, 90; 12600, 5850]", 1)
        old_zoom = "ZoomFactor    0.24"
        if text.count(old_zoom) != 1:
            raise RuntimeError("Unexpected r7 schematic zoom")
        text = text.replace(old_zoom, "ZoomFactor    0.08", 1)
        payload = text.encode("utf-8")
        packed = base64.b64encode(struct.pack(">I", len(payload)) + zlib.compress(payload, 9))
        root = MASK.sub(lambda m: m.group(1) + packed + m.group(3), root, count=1)
        with zipfile.ZipFile(temporary, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=5) as target:
            for member in source.namelist():
                target.writestr(member, root if member == "simulink/systems/system_root.xml" else source.read(member))
    temporary.replace(path)
    return count


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=VERSION_ROOT / "models")
    parser.add_argument("--duration", type=float, default=0.15)
    parser.add_argument("--scenario", choices=["normal", "sag", "both"], default="both")
    args = parser.parse_args()
    if args.duration < 0.12:
        raise ValueError("duration must include the 0.08 s UPS GPU load step")
    builder = load_r7_builder()
    scenarios = {"normal": [1], "sag": [2], "both": [1, 2]}[args.scenario]
    records = []
    for scenario in scenarios:
        label = "Normal" if scenario == 1 else "SourceSag_0p06pu_50to90ms"
        output = args.output_dir / f"Phase32_CampusCoupled_Averaged_{label}_r8.slx"
        record = builder.build_combined(scenario, output, args.duration)
        record["geometry_only_revision"] = True
        record["schematic_geometry_scale"] = 3
        record["scaled_component_positions"] = scale_geometry(output, 3)
        record["electrical_parameters_connections_solver_and_controller_sampling"] = "inherited unchanged from r7"
        records.append(record)
    metadata = VERSION_ROOT / "data" / "integrated_model_build_metadata_r8.json"
    metadata.parent.mkdir(parents=True, exist_ok=True)
    metadata.write_text(json.dumps(records, indent=2), encoding="utf-8")
    print(json.dumps(records, indent=2))


if __name__ == "__main__":
    main()
