"""Structural checks for r10's grouped result-signal routing diagnostic."""
from __future__ import annotations

import base64
import json
import re
import struct
import zlib
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "models"
META = ROOT / "data" / "integrated_model_build_metadata_r10.json"
MASK = re.compile(rb'<MaskParameter Name="PLECSData"[^>]*>.*?<Value>([A-Za-z0-9/+=]+)</Value>', re.S)
EXPECTED = [
    "Phase32_CampusCoupled_Averaged_Normal_r10.slx",
    "Phase32_CampusCoupled_Averaged_SourceSag_0p06pu_50to90ms_r10.slx",
]


def fail(message: str) -> None:
    raise SystemExit("FAIL: " + message)


def inspect_model(path: Path) -> dict:
    if not path.is_file():
        fail(f"missing model: {path.name}")
    with zipfile.ZipFile(str(path), "r") as archive:
        root = archive.read("simulink/systems/system_root.xml")
    match = MASK.search(root)
    if not match:
        fail(f"PLECSData mask missing: {path.name}")
    payload = base64.b64decode(match.group(1))[4:]
    schematic = zlib.decompress(payload).decode("utf-8")
    parents = {}

    def find(item):
        parents.setdefault(item, item)
        if parents[item] != item:
            parents[item] = find(parents[item])
        return parents[item]

    def union(a, b):
        parents[find(a)] = find(b)

    for block in re.findall(r"    Connection \{(.*?)\n    \}", schematic, re.S):
        source = re.search(r'SrcComponent\s+"([^"\n]+)"\s*\n\s*SrcTerminal\s+(\d+)', block)
        if not source:
            continue
        src = (source.group(1), int(source.group(2)))
        for destination in re.finditer(r'DstComponent\s+"([^"\n]+)"\s*\n\s*DstTerminal\s+(\d+)', block):
            union(src, (destination.group(1), int(destination.group(2))))

    def same_net(a, a_pin, b, b_pin):
        return (a, a_pin) in parents and (b, b_pin) in parents and find((a, a_pin)) == find((b, b_pin))

    checks = {
        "r10 identity": path.stem.endswith("_r10"),
        "original 11 input ports retained": 'Variable      "NumInputs"\n        Value         "11"' in schematic,
        "voltage-derived rectifier input power": all(x in schematic for x in (
            "R_RECT_BASE", "R_RECT_GPU", "pGridMeasured += gabc[k]*gabc[k]*gRectConductance")),
        "no ideal AC rectifier current sources": "Average unity-PF rectifier line" not in schematic,
        "six rectifier branch breakers": all(
            f"Campus rectifier {kind} input enable {phase}" in schematic
            for kind in ("base", "GPU") for phase in "ABC"),
        "six rectifier branch impedances": all(
            f"Campus rectifier {kind} input impedance {phase}" in schematic
            for kind in ("base", "GPU") for phase in "ABC"),
        "phase-A campus LV to UPS rectifier wired through meter and breakers": all((
            same_net("Campus LV bus phase voltage A", 1, "UPS_Utility impedance R A", 1),
            same_net("UPS_Utility impedance R A", 2, "UPS_UPS utility breaker A", 1),
            same_net("UPS_UPS utility breaker A", 2, "UPS_UPS grid phase A current", 1),
            same_net("UPS_UPS grid phase A current", 2, "UPS_Campus rectifier base input enable A", 1),
            same_net("UPS_UPS grid phase A current", 2, "UPS_Campus rectifier GPU input enable A", 1),
            same_net("UPS_Campus rectifier base input enable A", 2, "UPS_Campus rectifier base input impedance A", 1),
            same_net("UPS_Campus rectifier GPU input enable A", 2, "UPS_Campus rectifier GPU input impedance A", 1),
        )),
        "67 scalar output channels preserved through 11 grouped muxes":
            'Name          "Combined campus and UPS result channels"' in schematic
            and 'Variable      "Width"\n        Value         "[7 7 7 7 6 6 6 6 6 5 4]"' in schematic
            and all(f'Name          "{group} mux"' in schematic for group in (
                "BESS result group 1", "BESS result group 2", "BESS result group 3",
                "BESS result group 4", "UPS result group 1", "UPS result group 2",
                "UPS result group 3", "UPS result group 4", "UPS result group 5",
                "Campus result group 1", "Campus result group 2")),
        "local monitor retains supervisory-only command signals": all(x in schematic for x in (
            "UPS inactive command monitor mux", "UPS inactive command monitor")),
        "nine distant PLECS scopes omitted": all(x not in schematic for x in (
            "Campus LV bus voltages (V) mux", "UPS DC link voltage (V) mux",
            "UPS rectifier input currents mux", "UPS critical load phase voltages (V) mux")),
        "BESS state declaration corrected": 'Name          "Module controller and protection"' in schematic
            and 'Variable      "NumDiscStates"\n        Value         "14"' in schematic,
    }
    failed = [name for name, result in checks.items() if not result]
    if failed:
        fail(f"{path.name}: " + ", ".join(failed))
    return {"model": path.name, "checks": checks}


def main() -> None:
    if not META.is_file():
        fail("r10 metadata missing")
    metadata = json.loads(META.read_text(encoding="utf-8"))
    if len(metadata) != 2 or any(record.get("GFM_claim") is not False for record in metadata):
        fail("metadata count or explicit no-GFM distinction is invalid")
    records = [inspect_model(MODELS / name) for name in EXPECTED]
    earlier = ["Phase32_CampusCoupled_Averaged_Normal_r2.slx",
          "Phase32_CampusCoupled_Averaged_SourceSag_0p06pu_50to90ms_r2.slx"]
    earlier += ["Phase32_CampusCoupled_Averaged_Normal_r3.slx",
          "Phase32_CampusCoupled_Averaged_SourceSag_0p06pu_50to90ms_r3.slx",
          "Phase32_CampusCoupled_Averaged_Normal_r4.slx",
          "Phase32_CampusCoupled_Averaged_SourceSag_0p06pu_50to90ms_r4.slx",
          "Phase32_CampusCoupled_Averaged_Normal_r5.slx",
          "Phase32_CampusCoupled_Averaged_SourceSag_0p06pu_50to90ms_r5.slx"]
    # Regression invariant: r0/r1 artifacts remain present and are not replaced.
    prior = [
        "Phase32_CampusCoupled_Averaged_Normal.slx",
        "Phase32_CampusCoupled_Averaged_SourceSag_0p06pu_50to90ms.slx",
        "Phase32_CampusCoupled_Averaged_Normal_r1.slx",
        "Phase32_CampusCoupled_Averaged_SourceSag_0p06pu_50to90ms_r1.slx",
    ]
    missing = [name for name in prior + earlier if not (MODELS / name).is_file()]
    if missing:
        fail("preserved prior model(s) missing: " + ", ".join(missing))
    print(json.dumps({"status": "PASS_STRUCTURAL_ONLY", "models": records,
                      "prior_models_preserved": prior + earlier,
                      "note": "Structural checks do not prove PLECS compilation or simulation."}, indent=2))


if __name__ == "__main__":
    main()

