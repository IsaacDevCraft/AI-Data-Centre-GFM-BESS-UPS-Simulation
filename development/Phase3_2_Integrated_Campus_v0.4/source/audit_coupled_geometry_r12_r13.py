"""Static PLECS net/layout audit for the r12-r15 campus/UPS candidates.

This is a serialized-model inspection only. It does not compile or simulate
PLECS Blockset models and cannot establish electrical performance.
"""
import base64
import json
import re
import shutil
import zipfile
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "models"
OUT = ROOT / "results" / "integrated_campus_v0_4" / "r13_layout"
MASK = re.compile(
    rb'(<MaskParameter Name="PLECSData"[^>]*>.*?<Value>)([A-Za-z0-9/+=]+)(</Value>)', re.S
)
COMP = re.compile(r"    Component \{(.*?)\n    \}", re.S)


def schematic(path):
    with zipfile.ZipFile(str(path), "r") as archive:
        root = archive.read("simulink/systems/system_root.xml")
    match = MASK.search(root)
    if not match:
        raise ValueError("PLECSData is missing: " + path.name)
    return zlib.decompress(base64.b64decode(match.group(2))[4:]).decode("utf-8")


def components(text):
    found = []
    for block in COMP.findall(text):
        name = re.search(r'Name\s+"([^"\n]+)', block)
        kind = re.search(r"Type\s+(\S+)", block)
        pos = re.search(r"Position\s+\[(-?\d+)\s*,\s*(-?\d+)\]", block)
        if name and kind and pos:
            found.append({"name": name.group(1), "type": kind.group(1),
                          "x": int(pos.group(1)), "y": int(pos.group(2))})
    return found


def connections(text):
    result = []
    for match in re.finditer(r"    Connection \{", text):
        start = match.start()
        depth = 0
        end = None
        for index in range(match.end() - 1, len(text)):
            if text[index] == "{":
                depth += 1
            elif text[index] == "}":
                depth -= 1
                if depth == 0:
                    end = index + 1
                    break
        if end is None:
            continue
        block = text[start:end]
        src = re.search(r'SrcComponent\s+"([^"\n]+)"\s*\n\s*SrcTerminal\s+(\d+)', block)
        if not src:
            continue
        source = (src.group(1), int(src.group(2)))
        destinations = [(item.group(1), int(item.group(2))) for item in re.finditer(
            r'DstComponent\s+"([^"\n]+)"\s*\n\s*DstTerminal\s+(\d+)', block
        )]
        result.append((source, destinations))
    return result


def net_index(text):
    parent = {}

    def find(pin):
        parent.setdefault(pin, pin)
        if parent[pin] != pin:
            parent[pin] = find(parent[pin])
        return parent[pin]

    for source, destinations in connections(text):
        for destination in destinations:
            parent[find(source)] = find(destination)
    return parent, find


def connected(index, find, first, second):
    return first in index and second in index and find(first) == find(second)


def net_members(index, find, pin):
    if pin not in index:
        return []
    root = find(pin)
    return sorted("%s:%d" % item for item in index if find(item) == root)


def normalized(text):
    text = re.sub(r"(?m)^(\s*Position\s+)\[-?\d+\s*,\s*-?\d+\](.*)$", r"\1[POSITION]\2", text)
    text = re.sub(r"(?m)^(\s*Location\s+)\[[^\n]+$", r"\1[VIEWPORT]", text)
    text = re.sub(r"(?m)^(\s*ZoomFactor\s+)[^\n]+$", r"\1[ZOOM]", text)
    return text


def group_clearances(items, groups):
    nonrouting = [item for item in items if item["type"] not in
                  ("SignalMux", "SignalDemux", "Scope", "Output", "From", "Goto")]
    result = {}
    for name in groups:
        group = next((item for item in items if item["name"] == name), None)
        if group is None:
            continue
        pairs = sorted((abs(group["x"] - item["x"]) + abs(group["y"] - item["y"]), item["name"])
                       for item in nonrouting)
        if pairs:
            result[name] = {"position": [group["x"], group["y"]],
                            "nearest_nonrouting_component": pairs[0][1],
                            "manhattan_center_distance_units": pairs[0][0]}
    return result


def load_revision(pattern):
    matches = sorted(MODELS.glob(pattern))
    if not matches:
        raise FileNotFoundError("No model matches " + pattern)
    path = matches[0]
    text = schematic(path)
    return path, text, components(text), net_index(text)


paths = {}
texts = {}
parts = {}
nets = {}
for revision, pattern in (
    ("r12", "Phase32_CampusCoupled_SeparateUPS_Normal_r12.slx"),
    ("r13", "Phase32_CampusCoupled_SeparateUPS_Normal_r13.slx"),
    ("r14", "Phase32_CampusCoupled_SeparateUPS_Normal_r14.slx"),
    ("r15", "Phase32_CampusCoupled_Averaged_Normal_r15.slx"),
):
    paths[revision], texts[revision], parts[revision], nets[revision] = load_revision(pattern)

source = ("UPS_400 V utility phase A", 1)
series_r1 = ("UPS_Utility impedance R A", 1)
series_r2 = ("UPS_Utility impedance R A", 2)
breaker_in = ("UPS_UPS utility breaker A", 1)
breaker_out = ("UPS_UPS utility breaker A", 2)
meter_in = ("UPS_UPS grid phase A current", 1)
meter_out = ("UPS_UPS grid phase A current", 2)
ups_voltage_meter = ("UPS_Utility phase A voltage", 1)
campus_meter = ("Campus LV bus phase voltage A", 1)
campus_feeder = ("Campus LV feeder current A", 2)
campus_transformer_secondary = ("Campus service transformer 20 kV/0.4 kV A", 3)
campus_leakage_r_in = ("Campus transformer leakage R A", 1)
campus_leakage_l_out = ("Campus transformer leakage L A", 2)
campus_feeder_in = ("Campus LV feeder current A", 1)

checks = {
    "r12_to_r15_models_exist": all(path.is_file() for path in paths.values()),
    "r12_r13_are_coordinate_only_variants": normalized(texts["r12"]) == normalized(texts["r13"]),
    "r12_r13_ups_source_to_series_resistor_path_is_missing": all(
        not connected(nets[rev][0], nets[rev][1], source, series_r1) for rev in ("r12", "r13")
    ),
    "r14_ups_source_to_series_resistor_is_wired": connected(nets["r14"][0], nets["r14"][1], source, series_r1),
    "r14_series_resistor_to_breaker_is_wired": connected(nets["r14"][0], nets["r14"][1], series_r2, breaker_in),
    "r14_breaker_to_input_meter_is_wired": connected(nets["r14"][0], nets["r14"][1], breaker_out, meter_in),
    "r14_ups_source_is_separate_from_campus_lv_bus": not connected(
        nets["r14"][0], nets["r14"][1], source, campus_meter
    ),
    "r15_has_no_independent_ups_400v_source": not any(
        item["name"] == source[0] for item in parts["r15"]
    ),
    "r15_ups_rectifier_input_is_on_campus_lv_bus": connected(
        nets["r15"][0], nets["r15"][1], campus_meter, series_r1
    ),
    "r15_transformer_secondary_is_connected_to_campus_leakage": connected(
        nets["r15"][0], nets["r15"][1], campus_transformer_secondary, campus_leakage_r_in
    ),
    "r15_transformer_leakage_feeds_campus_lv_feeder": connected(
        nets["r15"][0], nets["r15"][1], campus_leakage_l_out, campus_feeder_in
    ),
    "r15_ups_branch_shares_campus_feeder_measurement_node": connected(
        nets["r15"][0], nets["r15"][1], campus_feeder, series_r1
    ),
}

groups = ["BESS result group %d mux" % index for index in range(1, 5)]
clearance = {rev: group_clearances(parts[rev], groups) for rev in ("r12", "r13", "r14", "r15")}
execution = {}
for revision in ("r14_separateUPS", "r15"):
    result_dir = ROOT / "results" / "integrated_campus_v0_4" / revision
    files = [str(path.relative_to(ROOT)) for path in result_dir.glob("*")] if result_dir.exists() else []
    raw_trace_present = any(
        (name.lower().endswith(".csv") or name.lower().endswith(".mat"))
        and (Path(name).name.lower().startswith("raw_") or "trace" in Path(name).name.lower())
        for name in files
    )
    log_path = result_dir / "Execution_Log.txt"
    log_lines = log_path.read_text(encoding="utf-8", errors="replace").splitlines() if log_path.is_file() else []
    execution[revision] = {
        "result_directory_exists": result_dir.exists(),
        "files_present": files,
        "execution_log_status_lines": [line for line in log_lines if line.startswith(("Status:", "FAIL", "PASS"))],
        "raw_time_trace_present": raw_trace_present,
        "native_time_domain_run_verified": raw_trace_present,
    }

report = {
    "author": "Isaac Oguns",
    "scope": "Serialized PLECS netlist and schematic-layout checks only; no compilation or time-domain validation.",
    "status": "STATIC_AUDIT_COMPLETE_NATIVE_SIMULATION_PENDING",
    "checks": checks,
    "all_static_checks_pass": all(checks.values()),
    "confirmed_findings": {
        "r12_r13": "The UPS phase-A source terminal 1 and series-resistor terminal 1 are not on a common serialized net. The r12/r13 node-renaming map collapsed source and post-breaker nodes; the source-to-impedance path is absent. This is a confirmed static defect in those diagnostic candidates.",
        "r14": "The separate-source diagnostic restores the phase-A source -> series resistor -> utility breaker -> grid-current-meter path. It remains electrically separate from campus LV and is not campus continuity evidence.",
        "r15": "The independent UPS source is absent and the UPS input impedance branch shares the campus LV bus/feeder node downstream of the service transformer. Static connectivity supports an integrated topology candidate, not operational validation.",
        "r6_r10": "Their repeated StartFcn overlap errors remain without an identified exact offending terminal. The r12/r13 mapping defect does not establish their root cause.",
    },
    "r12_r13_bess_mux_clearance": {rev: clearance[rev] for rev in ("r12", "r13")},
    "r14_r15_bess_mux_clearance": {rev: clearance[rev] for rev in ("r14", "r15")},
    "execution_evidence": execution,
    "limitations": [
        "Center-to-center layout distances are heuristic, not PLECS terminal-clearance measurements.",
        "Static net membership does not prove PLECS StartFcn success, numerical stability, or correct time-domain behavior.",
        "r14 standalone UPS and r15 campus-coupled models require native MATLAB R2024b/PLECS Blockset runs before any performance claim.",
    ],
}

OUT.mkdir(parents=True, exist_ok=True)
(OUT / "Geometry_Audit_r12_r15.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
lines = [
    "# Phase 3.2 r12–r15 static netlist and layout audit",
    "",
    "**Author:** Isaac Oguns  ",
    "**Evidence class:** Serialized model inspection only; no PLECS compile or time-domain result.",
    "",
    "## Findings",
    "",
    "The r12/r13 audit now identifies a concrete wiring defect in those diagnostic candidates. Their source-node mapping collapsed the UPS phase-A source node and the post-breaker grid node. In the serialized net graph, UPS source terminal 1 is not connected to the phase-A utility series resistor terminal 1. This is a confirmed r12/r13 defect, not an explanation for the earlier r6–r10 StartFcn failures.",
    "",
    "r14 uses distinct source and breaker-output node names. Static connectivity checks show source → phase-A series resistor → utility breaker → grid current meter. Its UPS has an independent 400 V source, so even a successful run would only test a separate-source diagnostic and would not demonstrate campus UPS continuity. The MATLAB R2024b/PLECS attempt failed at StartFcn with the unconnected-terminal/overlap error before time stepping; no raw trace was produced.",
    "",
    "r15 removes the independent UPS source and places the UPS rectifier input impedance on the campus LV bus downstream of the service transformer. This is the first structurally coupled candidate in this revision chain. MATLAB R2024b/PLECS was attempted for Normal and SourceSag_0p06pu_50to90ms; both stopped at the PLECS StartFcn unconnected-terminal/overlap check before time stepping. Neither attempt produced a raw simulation trace.",
    "",
    "The exact component responsible for r6–r10's repeated PLECS StartFcn overlap error remains unresolved. The r12/r13 defect was introduced in a later separate-source diagnostic and must not be retroactively assigned as the r6–r10 cause.",
    "",
    "## Static checks",
    "",
    "| Check | Result |",
    "|---|---|",
]
for name, passed in checks.items():
    lines.append("| %s | %s |" % (name.replace("_", " "), "PASS" if passed else "FAIL"))
lines += ["", "All rows inspect the serialized graph only. They are not simulation pass/fail results.", "",
          "## Layout heuristic", "",
          "The result-mux center-distance measurements remain in `Geometry_Audit_r12_r15.json`. They are Manhattan distances between symbol centers and cannot certify wire clearance. PLECS compilation is still decisive.", "",
          "## Native run status", "",
          "Native execution was attempted for r14 and for both r15 scenarios. r14 failed at PLECS StartFcn; r15 Normal and SourceSag also failed at PLECS StartFcn before time stepping. No r14/r15 raw time traces exist, so electrical performance remains untested. Four unused-meter cleanup notices seen in PLECS Diagnostics are informational and do not identify the overlap. r6–r10 failures and r11's no-UPS diagnostic evidence remain preserved in their original folders.", "",
          "## Required next validation", "",
          "1. Preserve the r14 and r15 startup failures and raw-trace absence as the current result.",
          "2. Use a minimal schematic isolation matrix to locate the exact offending overlap before changing the coupled topology.",
          "3. After a candidate starts, export campus LV voltage, UPS output voltage, rectifier current, BESS current, DC-link voltage, and energy terms from the same run.",
          "4. Only then assess critical-load continuity, fault response, and power balance; static connectivity is not a simulation pass.", ""]
(OUT / "Geometry_Audit_r12_r15.md").write_text("\n".join(lines), encoding="utf-8")
legacy_json = OUT / "Geometry_Audit_r12_r13.json"
legacy_md = OUT / "Geometry_Audit_r12_r13.md"
superseded = OUT / "superseded"
OUT.mkdir(parents=True, exist_ok=True)
superseded.mkdir(parents=True, exist_ok=True)
for legacy in (legacy_json, legacy_md):
    # Keep the archive path below the legacy Windows MAX_PATH limit.
    archive = superseded / ("orig_r12r13" + legacy.suffix)
    if legacy.exists() and not archive.exists():
        shutil.copy2(str(legacy), str(archive))
if legacy_json.exists():
    legacy_json.write_text(json.dumps({
        "status": "SUPERSEDED_BY_GEOMETRY_AUDIT_R12_R15",
        "correction_note": "The earlier r12-r13 report incorrectly treated a missing UPS source-to-series-resistor path as evidence of separate source and campus nets. The original is retained in the superseded subfolder; see the corrected r12-r15 report.",
        "corrected_report": "Geometry_Audit_r12_r15.json",
        "superseded_snapshot": "superseded/orig_r12r13.json",
    }, indent=2), encoding="utf-8")
if legacy_md.exists():
    legacy_md.write_text(
        "# Superseded r12–r13 static layout report\n\n"
        "This earlier report contained an incorrect interpretation of the serialized net graph. "
        "Its preserved snapshot is `superseded/orig_r12r13.md`. "
        "Use [`Geometry_Audit_r12_r15.md`](Geometry_Audit_r12_r15.md) for the corrected static findings. "
        "The corrected audit confirms the r12/r13 missing source-to-impedance path, documents the r14 repair, "
        "and checks the r15 campus bus connection. Native time-domain validation remains pending.\n",
        encoding="utf-8",
    )
print(json.dumps(report, indent=2))
