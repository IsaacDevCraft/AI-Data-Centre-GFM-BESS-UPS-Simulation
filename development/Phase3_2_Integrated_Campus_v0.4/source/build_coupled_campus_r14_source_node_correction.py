"""Build an averaged PLECS diagnostic with a standalone UPS beside the campus model.

This diagnostic combines the existing Phase 2 BESS converter seed with
the separately validated 250 kVA UPS bench, scaled to one 3 MVA campus slice.
It is a grid-following BESS reference case, not a GFM implementation. The
MATLAB/Simulink GFM cases remain a separate simulation environment.
"""
from __future__ import annotations

import argparse
import base64
import importlib.util
import json
import math
import re
import struct
import zipfile
import zlib
from pathlib import Path


HERE = Path(__file__).resolve().parent
VERSION_ROOT = HERE.parent
REPO_ROOT = HERE.parents[2]
TOOLS = REPO_ROOT / "src" / "04_PLECS_Models"
SEED = VERSION_ROOT / "models" / "seed" / "Phase2_PLECS_Averaged_seed.slx"
UPS_BENCH = TOOLS / "phase3_ups_control.cscript"
ROOT_XML = "simulink/systems/system_root.xml"
PLECS_MASK = re.compile(
    rb'(<MaskParameter Name="PLECSData"[^>]*>.*?<Value>)([A-Za-z0-9/+=]+)(</Value>)', re.S
)


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, str(path))
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Cannot load model builder: {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def scaled_ups_script() -> str:
    """Return the benchmark C-script with explicit 12x power scaling.

    The output demand is set to the one-module N-1 active rating derived in
    the v0.3 design basis (2.8125 MVA at 0.99 PF). Electrical battery values
    are scaled from the 250 kVA bench; this preserves their lineage and exposes
    the energy mismatch with the separate 0.6875 MWh nominal design value.
    """
    text = UPS_BENCH.read_text(encoding="utf-8")
    replacements = {
        "#define C_DC 0.020": "#define C_DC 0.24",
        "#define L_OUT 250e-6": "#define L_OUT 20.8333333333333e-6",
        "#define R_OUT 0.005": "#define R_OUT 0.000416666666666667",
        "#define P_RATED 250e3": "#define P_RATED 3.0e6",
        "#define P_OUT_RATED 247.5e3": "#define P_OUT_RATED 2.784375e6",
        "#define R_VIRTUAL_CURRENT_LIMIT 5.0": "#define R_VIRTUAL_CURRENT_LIMIT 0.416666666666667",
        "#define I_BAT_DIS_MAX 450.0": "#define I_BAT_DIS_MAX 5400.0",
        "#define I_BAT_CHG_MAX 60.0": "#define I_BAT_CHG_MAX 720.0",
        "#define I_RECT_DC_MAX 380.0": "#define I_RECT_DC_MAX 4560.0",
        "#define I_BAT_DC_MAX 450.0": "#define I_BAT_DC_MAX 5400.0",
        "#define P_BAT_DIS_MAX 300e3": "#define P_BAT_DIS_MAX 3.6e6",
        "#define P_BAT_CHG_MAX 25e3": "#define P_BAT_CHG_MAX 300e3",
        "#define Q_AH 81.9": "#define Q_AH 982.8",
        "#define R0 0.020": "#define R0 0.00166666666666667",
        "#define R1 0.003": "#define R1 0.00025",
        "#define KP_V 0.40": "#define KP_V 0.0333333333333333",
        "#define KI_V 500.0": "#define KI_V 41.6666666666667",
        "#define KP_DC 1500.0": "#define KP_DC 18000.0",
        "#define KI_DC 30000.0": "#define KI_DC 360000.0",
        "const double pLoadCommand = (t>=0.010 ? 200e3 : 0.0) + 47.5e3*(t>=0.080);":
            "const double pLoadCommand = (t>=0.010 ? 2.25e6 : 0.0) + 0.534375e6*(t>=0.080);",
        "Output(PLOAD_OUT) = ((P_OUT_RATED-47.5e3)*(t>=0.010) + 47.5e3*(t>=0.080))*vRamp*vRamp;":
            "Output(PLOAD_OUT) = ((P_OUT_RATED-0.534375e6)*(t>=0.010) + 0.534375e6*(t>=0.080))*vRamp*vRamp;",
    }
    for old, new in replacements.items():
        count = text.count(old)
        if count != 1:
            raise RuntimeError(f"UPS C-script scaling expected one match for {old!r}, found {count}")
        text = text.replace(old, new)

    # Revision 2 replaces the ideal commanded AC current sources with passive,
    # breaker-controlled unity-PF input impedances. Add their measured currents
    # to the C-script interface so DC-link rectifier power follows actual AC
    # campus power instead of the former current command.
    interface_changes = {
        "       VGRID_A, VGRID_B, VGRID_C, VDC, IINV_BUS };":
            "       VGRID_A, VGRID_B, VGRID_C, VDC, IINV_BUS, IGRID_A, IGRID_B, IGRID_C };",
        "const double vdc = InputSignal(0,VDC);":
            "const double vdc = InputSignal(0,VDC);\nconst double iGridabc[3] = {InputSignal(0,IGRID_A),InputSignal(0,IGRID_B),InputSignal(0,IGRID_C)};",
        "double id=0.0, iq=0.0, vd=0.0, vq=0.0, gd=0.0, gq=0.0, pmeas=0.0;":
            "double id=0.0, iq=0.0, vd=0.0, vq=0.0, gd=0.0, gq=0.0, pmeas=0.0, pGridMeasured=0.0;",
        "    pmeas += vabc[k]*iabc[k];":
            "    pmeas += vabc[k]*iabc[k];\n    pGridMeasured += gabc[k]*iGridabc[k];",
        "double pBatTerm = 0.0;\ndouble pGrid = 0.0;\ndouble pRectDc = 0.0;\ndouble irectDc = 0.0;\nconst int gridConnected = DiscState(GRID_OPEN)<0.5 && gridPu>0.05;\nif (gridConnected) {\n    const double charge = DiscState(DC_READY)>0.5 && DiscState(SOC)<SOC_MAX-1e-8 && gridPu>0.95 ? -P_BAT_CHG_MAX : 0.0;\n    const double pBatBusRequest = charge<0.0 ? charge/ETA_BAT_DC : ETA_BAT_DC*charge;\n    const double pGridRequest = fmax(0.0,(pRequiredDc-pBatBusRequest)/ETA_RECT);\n    const double pGridCeiling = SQRT3*VLL*I_GRID_MAX_RMS*gridPu;\n    const double pGridLimited = fmin(pGridRequest,pGridCeiling);\n    const double pRectDcRequest = ETA_RECT*pGridLimited;\n    const double iRectRequest = pRectDcRequest/fmax(1.0,vdc);\n    const double iRectInputLimit = ETA_RECT*pGridCeiling/fmax(1.0,vdc);\n    irectDc = fmin(I_RECT_DC_MAX,fmin(iRectRequest,iRectInputLimit));\n    pRectDc = irectDc*vdc;\n    pGrid = pRectDc/ETA_RECT;\n    if (DiscState(DC_READY)>0.5) {\n        const double pBatteryBus = pRequiredDc-pRectDc;\n        pBatTerm = pBatteryBus>=0.0 ? pBatteryBus/ETA_BAT_DC : pBatteryBus*ETA_BAT_DC;\n    }\n} else {\n    pBatTerm = pRequiredDc/ETA_BAT_DC;\n}":
            "double pBatTerm = 0.0;\ndouble pGrid = 0.0;\ndouble pRectDc = 0.0;\ndouble irectDc = 0.0;\nconst int gridConnected = DiscState(GRID_OPEN)<0.5 && gridPu>0.05;\nif (gridConnected) {\n    const double pGridCeiling = SQRT3*VLL*I_GRID_MAX_RMS*gridPu;\n    // The branch resistors draw actual power from the coupled LV network.\n    // Clamp only the averaged DC conversion path to the UPS ratings.\n    pGrid = fmin(fmax(0.0,pGridMeasured),pGridCeiling);\n    pRectDc = fmin(ETA_RECT*pGrid,I_RECT_DC_MAX*fmax(0.0,vdc));\n    irectDc = pRectDc/fmax(1.0,vdc);\n    if (DiscState(DC_READY)>0.5) {\n        const double pBatteryBus = pRequiredDc-pRectDc;\n        pBatTerm = pBatteryBus>=0.0 ? pBatteryBus/ETA_BAT_DC : pBatteryBus*ETA_BAT_DC;\n    }\n} else {\n    pBatTerm = pRequiredDc/ETA_BAT_DC;\n}"
    }
    for old, new in interface_changes.items():
        count = text.count(old)
        if count != 1:
            raise RuntimeError(f"Revision 2 UPS C-script patch expected one match, found {count}: {old[:90]!r}")
        text = text.replace(old, new)

    # Keep the original 11-input CScript interface. The rectifier input power
    # is inferred from the measured phase voltage and known branch impedance;
    # branch ammeters are retained in the output vector for independent audit.
    r5_changes = {
        "       VGRID_A, VGRID_B, VGRID_C, VDC, IINV_BUS, IGRID_A, IGRID_B, IGRID_C };":
            "       VGRID_A, VGRID_B, VGRID_C, VDC, IINV_BUS };",
        "const double vdc = InputSignal(0,VDC);\nconst double iGridabc[3] = {InputSignal(0,IGRID_A),InputSignal(0,IGRID_B),InputSignal(0,IGRID_C)};":
            "const double vdc = InputSignal(0,VDC);",
        "#define ETA_INV 0.985":
            "#define ETA_INV 0.985\n#define P_RECT_BASE_OUT 2.25e6\n#define P_RECT_GPU_OUT 0.534375e6\n#define R_RECT_BASE (VLL*VLL/(P_RECT_BASE_OUT/(ETA_INV*ETA_RECT)))\n#define R_RECT_GPU (VLL*VLL/(P_RECT_GPU_OUT/(ETA_INV*ETA_RECT)))",
        "double id=0.0, iq=0.0, vd=0.0, vq=0.0, gd=0.0, gq=0.0, pmeas=0.0, pGridMeasured=0.0;":
            "double id=0.0, iq=0.0, vd=0.0, vq=0.0, gd=0.0, gq=0.0, pmeas=0.0, pGridMeasured=0.0;\nconst double gRectConductance = (t>=0.010 ? 1.0/R_RECT_BASE : 0.0) + (t>=0.080 ? 1.0/R_RECT_GPU : 0.0);",
        "    pGridMeasured += gabc[k]*iGridabc[k];":
            "    pGridMeasured += gabc[k]*gabc[k]*gRectConductance;",
    }
    for old, new in r5_changes.items():
        count = text.count(old)
        if count != 1:
            raise RuntimeError(f"Revision 5 UPS C-script patch expected one match, found {count}: {old[:90]!r}")
        text = text.replace(old, new)
    return text


def set_parameter(lines: list[str], component_name: str, parameter: str, value: str) -> None:
    """Change one named PLECS component parameter in a generated schematic."""
    component_start = None
    component_end = None
    target = f'Name          "{component_name}"'
    for i, line in enumerate(lines):
        if line.strip() == target:
            # Find this component's closing brace using indentation structure.
            start = i
            while start >= 0 and lines[start].strip() != "Component {":
                start -= 1
            end = i + 1
            while end < len(lines) and lines[end] != "    }":
                end += 1
            component_start, component_end = start, end
            break
    if component_start is None or component_end is None:
        raise RuntimeError(f"PLECS component not found: {component_name}")
    for i in range(component_start, component_end):
        if lines[i].strip() == f'Variable      "{parameter}"':
            if i + 1 >= component_end or not lines[i + 1].strip().startswith("Value"):
                raise RuntimeError(f"Malformed parameter {parameter} in {component_name}")
            lines[i + 1] = f'        Value         "{value}"'
            return
    raise RuntimeError(f"Parameter {parameter} not found in {component_name}")


def move_component(circuit, name: str, xy: tuple[int, int]) -> None:
    """Reposition one symbol without changing its electrical terminals or nets."""
    target = f'Name          "{name}"'
    for index, line in enumerate(circuit.components):
        if line.strip() != target:
            continue
        start = index
        while start >= 0 and circuit.components[start].strip() != "Component {":
            start -= 1
        end = index + 1
        while end < len(circuit.components) and circuit.components[end] != "    }":
            end += 1
        for position in range(start, end):
            if circuit.components[position].strip().startswith("Position"):
                circuit.components[position] = f"      Position      [{xy[0]}, {xy[1]}]"
                return
        raise RuntimeError(f"Position not found for {name}")
    raise RuntimeError(f"Component not found for position change: {name}")


def component_name(line: str) -> str | None:
    match = re.match(r'^\s*Name\s+"([^"\\]*(?:\\.[^"\\]*)*)"\s*$', line)
    return match.group(1) if match else None


def remove_components(circuit, names: set[str]) -> None:
    """Remove named component blocks and every terminal reference to them."""
    kept = []
    index = 0
    while index < len(circuit.components):
        if circuit.components[index].strip() != "Component {":
            kept.append(circuit.components[index])
            index += 1
            continue
        start = index
        index += 1
        block = [circuit.components[start]]
        found_name = None
        while index < len(circuit.components):
            line = circuit.components[index]
            block.append(line)
            found_name = component_name(line) or found_name
            index += 1
            if line == "    }":
                break
        if found_name not in names:
            kept.extend(block)
    circuit.components = kept
    for node in list(circuit.net):
        circuit.net[node] = [pin for pin in circuit.net[node] if pin[0] not in names]
        if not circuit.net[node]:
            del circuit.net[node]
    if hasattr(circuit, "signal_sources"):
        for node, source in list(circuit.signal_sources.items()):
            if source[0] in names:
                del circuit.signal_sources[node]


def prune_orphaned_result_fanouts(circuit) -> list[str]:
    """Drop only BESS From blocks made orphaned by removing the old output mux."""
    removed = []
    while True:
        orphan_components = set()
        unsupported = []
        for node, pins in circuit.net.items():
            if len(pins) != 1:
                continue
            if node.startswith("$Fanout") and pins[0][0].startswith("Signal receive "):
                orphan_components.add(pins[0][0])
            elif node.startswith("$unused"):
                continue
            else:
                unsupported.append((node,pins))
        if unsupported:
            raise ValueError(f"Unconnected non-fanout terminals remain: {unsupported}")
        if not orphan_components:
            return removed
        removed.extend(sorted(orphan_components))
        remove_components(circuit,orphan_components)


def prefix_ups_standalone(circuit) -> None:
    """Namespace the UPS while keeping its 400 V source separate from campus."""
    renamed_components = []
    for line in circuit.components:
        name = component_name(line)
        renamed_components.append(
            re.sub(r'^(\s*Name\s+")([^"]+)("\s*)$', r'\1UPS_\2\3', line)
            if name is not None else line
        )
    circuit.components = renamed_components

    def node_name(node: str) -> str:
        # Preserve the three distinct UPS AC nodes: source side, breaker output,
        # and rectifier input. r12 incorrectly mapped SRC_A and GRID_A to the
        # same UPS_GRID_A key, collapsing the series impedance/breaker path.
        for phase in "ABC":
            if node == f"SRC_{phase}":
                return f"UPS_SOURCE_{phase}"
            if node == f"GRID_{phase}":
                return f"UPS_BREAKER_OUT_{phase}"
            if node == f"RECT_{phase}":
                return f"UPS_RECTIFIER_{phase}"
        if node == "GRID_N":
            return "UPS_GRID_N"
        if node.startswith("$"):
            return "$UPS_" + node[1:].replace(" ", "_")
        return "UPS_" + node

    mapped_nodes = [node_name(node) for node in circuit.net]
    if len(mapped_nodes) != len(set(mapped_nodes)):
        raise RuntimeError("UPS standalone node renaming is not one-to-one")

    circuit.net = {node_name(node): [("UPS_" + name, terminal) for name, terminal in pins]
                   for node, pins in circuit.net.items()}
    if hasattr(circuit, "signal_sources"):
        circuit.signal_sources = {
            node_name(node): ("UPS_" + name, terminal)
            for node, (name, terminal) in circuit.signal_sources.items()
        }


def shift_positions(circuit, dx: int, dy: int = 0) -> None:
    shifted = []
    pattern = re.compile(r'^(\s*Position\s+\[)(-?\d+)\s*,\s*(-?\d+)(\].*)$')
    for line in circuit.components:
        match = pattern.match(line)
        if match:
            line = (f"{match.group(1)}{int(match.group(2))+dx}, "
                    f"{int(match.group(3))+dy}{match.group(4)}")
        shifted.append(line)
    circuit.components = shifted


def merge_circuit(base, addition) -> None:
    base.components.extend(addition.components)
    for node, pins in addition.net.items():
        base.net[node].extend(pins)


def branch_source_impedance(circuit, phase: str, resistance_ohm: float, inductance_h: float) -> None:
    source_name = f"Utility 50 Hz {phase}"
    voltage_meter = f"Utility source voltage {phase}"
    grid_node = f"GRID {phase}"
    source_node = f"UTILITY_SOURCE_{phase}"
    # Move the source behind a 50 Hz Thevenin R-L branch.
    circuit.net[grid_node] = [pin for pin in circuit.net[grid_node]
                              if pin not in {(source_name, 1), (voltage_meter, 1)}]
    circuit.net.setdefault(source_node, []).append((source_name, 1))
    circuit.net.setdefault(source_node, []).append((voltage_meter, 1))
    circuit.resistance(f"Utility Thevenin R {phase}", (1240, 105 + 150*"ABC".index(phase)),
                       grid_node, f"GRID_R_{phase}", f"{resistance_ohm:.15g}")
    circuit.current(f"Utility source current {phase}", (1290, 105 + 150*"ABC".index(phase)),
                    f"GRID_R_{phase}", f"GRID_METER_{phase}", f"$Utility_I_{phase}")
    circuit.inductance(f"Utility Thevenin L {phase}", (1340, 105 + 150*"ABC".index(phase)),
                       f"GRID_METER_{phase}", source_node, f"{inductance_h:.15g}")


def add_campus_lv(circuit, ups_module) -> dict[str, float]:
    """Add the 20 kV/0.4 kV service transformer and residual campus load."""
    frequency_hz = 50.0
    v_ll_lv_v = 400.0
    p_slice_w = 3.125e6
    p_ups_w = 2.784375e6
    p_noncritical_w = p_slice_w - p_ups_w
    pf_noncritical = 0.98

    # Transformer parameters: 4 MVA equivalent, 0.006 pu R and 0.05625 pu X,
    # on the 3.75 MVA/20 kV development slice. Values refer to the 0.4 kV side.
    zbase_lv = v_ll_lv_v**2 / 3.75e6
    r_pu = 0.006
    x_pu = 0.05625
    r_lv = r_pu * zbase_lv
    x_lv = x_pu * zbase_lv
    l_lv = x_lv / (2.0 * math.pi * frequency_hz)

    # Utility SCR=10, X/R=10 on the 3.75 MVA and 20 kV base.
    zbase_mv = 20_000.0**2 / 3.75e6
    zmag = zbase_mv / 10.0
    r_grid = zmag / math.sqrt(1.0 + 10.0**2)
    l_grid = (10.0 * r_grid) / (2.0 * math.pi * frequency_hz)

    q_noncritical_var = p_noncritical_w * math.tan(math.acos(pf_noncritical))
    r_load = v_ll_lv_v**2 / p_noncritical_w
    l_load = v_ll_lv_v**2 / (2.0 * math.pi * frequency_hz * q_noncritical_var)

    for k, phase in enumerate("ABC"):
        y = 110 + 150*k
        # 20 kV/400 V ideal ratio plus explicitly represented equivalent series
        # leakage on the low-voltage side.
        circuit.part("Transformer", f"Campus service transformer 20 kV/0.4 kV {phase}",
                     (1435, y), [f"PCC {phase}", "MV N", f"SERVICE_SEC_{phase}", "CAMPUS_LV_N"],
                     {"Windings": "[1 1]", "n": "[20000 400]", "Polarity": "+",
                      "Lm": "inf", "im0": 0}, "right")
        circuit.resistance(f"Campus transformer leakage R {phase}", (1500, y+45),
                           f"SERVICE_SEC_{phase}", f"SERVICE_R_{phase}", f"{r_lv:.15g}")
        circuit.inductance(f"Campus transformer leakage L {phase}", (1570, y+45),
                           f"SERVICE_R_{phase}", f"LV_METER_IN_{phase}", f"{l_lv:.15g}")
        circuit.current(f"Campus LV feeder current {phase}", (1630, y+45),
                        f"LV_METER_IN_{phase}", f"CAMPUS_LV_{phase}", f"$LV_I_{phase}")
        circuit.voltage(f"Campus LV bus phase voltage {phase}", (1690, y+95),
                        f"CAMPUS_LV_{phase}", "CAMPUS_LV_N", f"$LV_V_{phase}")
        circuit.resistance(f"Campus noncritical load R {phase}", (1750, y),
                           f"CAMPUS_LV_{phase}", f"NC_R_{phase}", f"{r_load:.15g}")
        circuit.inductance(f"Campus cooling and auxiliary load L {phase}", (1815, y),
                           f"NC_R_{phase}", "CAMPUS_LV_N", f"{l_load:.15g}")
    circuit.part("Ground", "Campus LV neutral reference", (1690, 600), ["CAMPUS_LV_N"], direction="up")

    # Parameter audit data kept alongside the generated model.
    return {
        "frequency_Hz": frequency_hz,
        "campus_slice_active_MW": p_slice_w/1e6,
        "ups_n_minus_1_output_MW": p_ups_w/1e6,
        "noncritical_load_MW": p_noncritical_w/1e6,
        "noncritical_load_pf_lagging": pf_noncritical,
        "noncritical_load_R_ohm_per_phase_wye": r_load,
        "noncritical_load_L_H_per_phase_wye": l_load,
        "grid_SCR": 10.0,
        "grid_X_over_R": 10.0,
        "utility_Thevenin_R_ohm_per_phase": r_grid,
        "utility_Thevenin_L_H_per_phase": l_grid,
        "service_transformer_rating_MVA_assumption": 4.0,
        "service_transformer_R_pu": r_pu,
        "service_transformer_X_pu": x_pu,
        "service_transformer_R_ohm_LV_per_phase": r_lv,
        "service_transformer_L_H_LV_per_phase": l_lv,
    }


def append_signal_scope(circuit, name: str, signals: list[str], xy: tuple[int, int]) -> None:
    mux_name = name + " mux"
    vector_node = "$SCOPE_" + re.sub(r"[^A-Za-z0-9]+", "_", name)
    circuit.part("SignalMux", mux_name, xy, [vector_node, *signals], {"Width": len(signals)})
    for index, signal in enumerate(signals, start=2):
        circuit.net[signal].append((mux_name, index))
    scope_name = name
    circuit.part("Scope", scope_name, (xy[0]+300, xy[1]), [vector_node])
    circuit.net[vector_node] = [(mux_name, 1), (scope_name, 1)]


def rename_ups_bus_source_nodes(circuit) -> None:
    """Move the three UPS local utility sources out of the campus-coupled path.

    The source components are removed; their former phase/neutral terminals
    become the common LV bus connections. Their unused source commands remain
    visible on a labelled diagnostic scope.
    """
    names = {f"400 V utility phase {phase}" for phase in "ABC"}
    remove_components(circuit, names)


def build_combined(scenario: int, output: Path, duration_s: float) -> dict:
    bess_builder = load_module("phase2_native_builder", TOOLS / "build_native_schematic.py")
    ups_builder = load_module("phase3_ups_builder_r5", TOOLS / "build_phase3_ups_schematics.py")
    # Build the UPS circuit from its separate, documented bench seed with a
    # scaled controller source in this development directory.
    scaled_source = scaled_ups_script()
    ups_source_dir = HERE / "r5_ups_source"
    ups_source_dir.mkdir(exist_ok=True)
    (ups_source_dir / "phase3_ups_control.cscript").write_text(scaled_source, encoding="utf-8")
    ups_builder.WORK = ups_source_dir
    ups = ups_builder.build_circuit("Averaged", 25e-6, 0.80, False, False, 0.0, 0.0)
    # PLECS 5 reports symbol-terminal overlaps inherited from the source UPS
    # diagram. These position-only changes separate symbols; circuit nets and
    # component parameter values are not altered.
    for name, xy in {
        "UPS supervisor, PWM and battery states": (425, 1200),
        "UPS supervisory commands": (600, 1200),
        "UPS measurements to control": (245, 1200),
        "Utility impedance R C": (375, 500),
        "UPS grid phase C current": (550, 550),
        "UPS utility neutral reference": (900, 500),
    }.items():
        move_component(ups, name, xy)
    # Measure voltage at the actual rectifier input node downstream of the
    # UPS input impedance and breaker, still supplied by the shared campus LV.
    for phase in "ABC":
        meter = f"Utility phase {phase} voltage"
        ups.net[f"SRC_{phase}"] = [pin for pin in ups.net[f"SRC_{phase}"] if pin != (meter, 1)]
        ups.net[f"RECT_{phase}"].append((meter, 1))
    set_parameter(ups.components, "Utility impedance R A", "R", "0.000416666666666667")
    set_parameter(ups.components, "Utility impedance R B", "R", "0.000416666666666667")
    set_parameter(ups.components, "Utility impedance R C", "R", "0.000416666666666667")

    # The former ideal current-source rectifier was the controlling source in
    # the r1 PLECS state/source-dependence diagnostics. Replace only this AC
    # interface with voltage-dependent passive input demand. Actual branch
    # current and voltage are measured and used to balance the DC link.
    remove_components(ups, {f"Average unity-PF rectifier line {p}" for p in "ABC"})
    p_base_ac = 2.25e6/(0.985*0.985)
    p_gpu_ac = 0.534375e6/(0.985*0.985)
    r_base = 400.0**2/p_base_ac
    r_gpu = 400.0**2/p_gpu_ac
    for k, phase in enumerate("ABC"):
        y = 120 + 125*k
        ups.part("Breaker", f"Campus rectifier base input enable {phase}", (600, y),
                 [f"RECT_{phase}", f"RECT_BASE_SW_{phase}", "$Cmd12"],
                 {"s_init": 0, "SwitchModel": 1, "f_grid": 0})
        ups.resistance(f"Campus rectifier base input impedance {phase}", (700, y),
                       f"RECT_BASE_SW_{phase}", "GRID_N", f"{r_base:.15g}")
        ups.part("Breaker", f"Campus rectifier GPU input enable {phase}", (600, y+65),
                 [f"RECT_{phase}", f"RECT_GPU_SW_{phase}", "$Cmd25"],
                 {"s_init": 0, "SwitchModel": 1, "f_grid": 0})
        ups.resistance(f"Campus rectifier GPU input impedance {phase}", (700, y+65),
                       f"RECT_GPU_SW_{phase}", "GRID_N", f"{r_gpu:.15g}")

    # Load impedances scale by the 11.25 demand factor so the synthetic critical
    # load reaches 2.784375 MW at 400 V, PF 0.99.
    scale_load = 11.25
    for phase in "ABC":
        set_parameter(ups.components, f"Critical IT and auxiliary base R {phase}", "R",
                      f"{0.78408000000000/scale_load:.15g}")
        set_parameter(ups.components, f"Critical IT and auxiliary base L {phase}", "L",
                      f"{0.00035563283110969/scale_load:.15g}")
        set_parameter(ups.components, f"Synthetic GPU increment R {phase}", "R",
                      f"{3.3013894736842/scale_load:.15g}")
        set_parameter(ups.components, f"Synthetic GPU increment L {phase}", "L",
                      f"{0.0014974013941461/scale_load:.15g}")

    # Keep the UPS bench's own 400 V source and namespace every UPS node. This
    # diagnostic retains both schematics but does not couple the UPS input to
    # the campus LV network.
    prefix_ups_standalone(ups)
    shift_positions(ups, 1900)

    bess = bess_builder.model(0)
    # The preserved Phase 2 C-script enumerates ID_INT..UV_TIMER, i.e. 14
    # discrete states, but its wrapper declared 13. Allocate the existing
    # controller state vector correctly; no equation, gain, rating or limit is
    # changed. r2 remains preserved with the original initialization failure.
    set_parameter(bess.components, "Module controller and protection", "NumDiscStates", "14")
    # The source command and controller are a grid-following module reference.
    # Scenario 1 is the normal case; scenario 2 applies the preserved 6% source
    # residual between 50 and 90 ms from the Phase 2 seed C-script.
    if scenario not in (1, 2):
        raise ValueError("scenario must be 1 (normal) or 2 (60 ms, 0.06 pu source sag)")
    bess_text = "\n".join(bess.components)
    old_param = 'Value         "2.5e-5, 0, 1"'
    new_param = f'Value         "2.5e-5, 0, {scenario}"'
    if bess_text.count(old_param) != 1:
        raise RuntimeError("Unexpected Phase 2 BESS controller parameter vector")
    bess.components = bess_text.replace(old_param, new_param).split("\n")

    # Delete the original 2.5 MW MV load so the integrated campus receives a
    # separately allocated 2.784375 MW UPS critical load and 0.340625 MW LV
    # noncritical load. Preserve the BESS electrical plant and limits.
    remove_components(bess, {f"IT and auxiliary admittance {p}" for p in "ABC"} |
                      {f"Cooling lagging admittance {p}" for p in "ABC"})

    frequency_hz = 50.0
    v_ll_mv_v = 20_000.0
    sbase_va = 3.75e6
    zbase = v_ll_mv_v**2/sbase_va
    zmag = zbase/10.0
    rgrid = zmag/math.sqrt(101.0)
    lgrid = 10.0*rgrid/(2*math.pi*frequency_hz)
    for phase in "ABC":
        branch_source_impedance(bess, phase, rgrid, lgrid)

    # Add campus LV network before joining the UPS input nodes.
    parameters = add_campus_lv(bess, ups_builder)

    # Merge the UPS circuit into the same schematic but preserve its separate
    # 400 V source. This is a startup isolation experiment, not an electrically
    # integrated campus/UPS simulation.
    merge_circuit(bess, ups)

    # r14 layout-isolation diagnostic: keep grouped signal routing but move
    # result muxes and monitor blocks clear of both electrical subsystems.
    command_monitor = "UPS inactive command monitor mux"
    command_scope = "UPS inactive command monitor"
    command_vector = "$R9_UNUSED_COMMANDS"
    command_signals = [f"$UPS_Cmd{k}" for k in range(13, 19)]
    bess.part("SignalMux", command_monitor, (7800, 1450),
              [command_vector, *command_signals], {"Width": len(command_signals)})
    bess.net[command_vector] = [(command_monitor, 1)]
    bess.part("Scope", command_scope, (8200, 1450), [command_vector])
    bess.net[command_vector].append((command_scope, 1))

    # Remove both source output muxes. PLECS SignalMux accepts vector inputs,
    # so retain output ordering while grouping nearby BESS, UPS, and campus
    # channels into smaller muxes. This tests whether the single large mux and
    # its long signal fanout caused the terminal-overlap startup failure.
    remove_components(bess, {"Out1", "UPS_Out1", "Named result channels",
                             "UPS_Named UPS result channels"})
    circuit_results = "$CAMPUS_ALL_RESULTS"
    bess_channels = ["$IA", "$IB", "$IC", "$Vdc", "$Ibat", "$PCC A", "$PCC B", "$PCC C",
                     "$Cmd12", "$Cmd13", "$Cmd14", "$Pole A", "$Pole B", "$Pole C",
                     "$Grid A", "$Grid B", "$Grid C", "$Cmd11", *[f"$Cmd{i}" for i in range(10)]]
    ups_channels = ["$UPS_GridImeasA", "$UPS_GridImeasB", "$UPS_GridImeasC", "$UPS_Vdc",
                    "$UPS_Cmd19", "$UPS_VoutA", "$UPS_VoutB", "$UPS_VoutC", "$UPS_Cmd20",
                    "$UPS_Cmd21", "$UPS_Cmd22", "$UPS_PoleA", "$UPS_PoleB", "$UPS_PoleC",
                    "$UPS_GridVA", "$UPS_GridVB", "$UPS_GridVC", "$UPS_Cmd11",
                    *[f"$UPS_Cmd{i}" for i in range(6)], "$UPS_IoutA", "$UPS_IoutB", "$UPS_IoutC",
                    "$UPS_Cmd9", "$UPS_Cmd10", "$UPS_Cmd24"]
    campus_channels = [*[f"$LV_V_{p}" for p in "ABC"], *[f"$LV_I_{p}" for p in "ABC"],
                       *[f"$Utility_I_{p}" for p in "ABC"]]
    all_channels = bess_channels + ups_channels + campus_channels
    if len(all_channels) != 67:
        raise RuntimeError(f"Expected 67 scalar outputs, got {len(all_channels)}")
    groups = [
        ("BESS result group 1", bess_channels[0:7], (3800, 250)),
        ("BESS result group 2", bess_channels[7:14], (3800, 600)),
        ("BESS result group 3", bess_channels[14:21], (3800, 950)),
        ("BESS result group 4", bess_channels[21:28], (3800, 1300)),
        ("UPS result group 1", ups_channels[0:6], (5000, 200)),
        ("UPS result group 2", ups_channels[6:12], (5000, 500)),
        ("UPS result group 3", ups_channels[12:18], (5000, 800)),
        ("UPS result group 4", ups_channels[18:24], (5000, 1100)),
        ("UPS result group 5", ups_channels[24:30], (5000, 1400)),
        ("Campus result group 1", campus_channels[0:5], (6200, 1650)),
        ("Campus result group 2", campus_channels[5:9], (7000, 1650)),
    ]
    group_nodes = []
    group_widths = []
    for index, (group_name, signals, xy) in enumerate(groups, start=1):
        node = f"$R10_RESULT_GROUP_{index}"
        mux_name = f"{group_name} mux"
        bess.part("SignalMux", mux_name, xy, [node, *signals], {"Width": len(signals)})
        bess.net[node] = [(mux_name, 1)]
        group_nodes.append(node)
        group_widths.append(len(signals))
    final_mux = "Combined campus and UPS result channels"
    final_xy = (8500, 850)
    bess.part("SignalMux", final_mux, final_xy, [circuit_results, *group_nodes],
              {"Width": "[" + " ".join(str(width) for width in group_widths) + "]"})
    for port, node in enumerate(group_nodes, start=2):
        bess.net[node].append((final_mux, port))
    bess.net[circuit_results] = [(final_mux, 1)]
    # The PLECS output vector remains 67 channels: 28 BESS + 30 UPS + 9 campus.
    bess.part("Output", "Out1", (8800, 850), [circuit_results], {"Index": 1, "Width": -1})
    pruned_result_routes = prune_orphaned_result_fanouts(bess)

    # Direction of generated signal wires is explicit. BESS/UPS signals already
    # have a source first; newly created result/scope vectors are set above.
    # Keep new signals as native PLECS branches; the UPS builder uses direct
    # branching. Restore producer-first order for UPS demultiplexer outputs.
    for node, pins in list(bess.net.items()):
        if not node.startswith("$") or len(pins) < 2:
            continue
        if node == circuit_results or node.startswith("$SCOPE_"):
            continue
        # BESS source/sensor components precede sinks, as produced by its native
        # builder. UPS SignalDemux outputs are explicitly moved to the first port.
        source = None
        if pins[0][0] == "UPS_UPS supervisory commands":
            source = pins[0]
        if source is not None:
            bess.net[node] = [source, *(pin for pin in pins if pin != source)]

    # Render one circuit payload into the existing, readable averaged shell.
    with zipfile.ZipFile(str(SEED), "r") as source_zip:
        root = source_zip.read(ROOT_XML)
        match = PLECS_MASK.search(root)
        if not match:
            raise RuntimeError(f"PLECS mask not found in seed: {SEED}")
        header = zlib.decompress(base64.b64decode(match.group(2))[4:]).decode("utf-8")
        header = header.split("  Schematic {", 1)[0]
        lines = ["  Schematic {", "    Location      [0, 30; 9000, 1950]", "    ZoomFactor    0.14",
                 "    SliderPosition [0, 0]", "    ShowBrowser   off", "    BrowserWidth  100",
                 *bess.components, *bess.wire(), "  }", "}"]
        payload = (header + "\n".join(lines) + "\n").encode("utf-8")
        packed = base64.b64encode(struct.pack(">I", len(payload)) + zlib.compress(payload, 9))
        root = PLECS_MASK.sub(lambda m: m.group(1)+packed+m.group(3), root, count=1)
        root = root.replace(b"Phase2NativeRaw", b"Phase32CampusCoupledRaw")
        # Preserve the original 28 BESS scopes and add one named scope showing
        # all 39 UPS/campus channels. Total vector width = 67.
        old_widths = b"[3 1 1 3 1 1 1 3 3 1 6 3 1]"
        new_widths = b"[3 1 1 3 1 1 1 3 3 1 6 3 1 39]"
        if root.count(old_widths) != 1:
            raise RuntimeError("Unexpected Phase 2 top-level scope grouping")
        root = root.replace(old_widths, new_widths, 1)
        root = root.replace(b'<PortCounts in="1" out="13"/>', b'<PortCounts in="1" out="14"/>', 1)
        if b'Name="Electrical channel groups"' not in root:
            raise RuntimeError("Top-level Simulink channel demux not found")
        # Add a Simulink Scope for the UPS + campus diagnostic vector.
        scope_xml = (b'<Block BlockType="Scope" Name="UPS and campus LV diagnostics" SID="18">'
                     b'<PortCounts in="1"/><P Name="Position">[560, 800, 760, 826]</P>'
                     b'<P Name="ZOrder">18</P><P Name="NumInputPorts">1</P>'
                     b'<P Name="Floating">off</P></Block>')
        outer_end = root.rfind(b"</System>")
        if outer_end < 0:
            raise RuntimeError("Cannot find top-level Simulink System closing tag")
        root = root[:outer_end] + scope_xml + root[outer_end:]
        line_xml = (b'<Line><P Name="ZOrder">21</P><P Name="Src">4#out:14</P>'
                    b'<P Name="Points">[90, 0; 0, 55; 150, 0]</P>'
                    b'<P Name="Dst">18#in:1</P></Line>')
        outer_end = root.rfind(b"</System>")
        root = root[:outer_end] + line_xml + root[outer_end:]
        # Describe the combined circuit at the top level and on its output.
        root = root.replace(b"Electrical channel groups", b"BESS and campus electrical channel groups")
        output.parent.mkdir(parents=True, exist_ok=True)
        if output.exists():
            raise FileExistsError(f"Refusing to overwrite an existing model: {output}")
        temporary = output.with_suffix(".slx.part")
        with zipfile.ZipFile(str(temporary), "w", compression=zipfile.ZIP_DEFLATED, compresslevel=5) as target:
            for member in source_zip.namelist():
                target.writestr(member, root if member == ROOT_XML else source_zip.read(member))
    temporary.replace(output)
    return {
        "model": str(output), "scenario": scenario, "duration_s": duration_s,
        "PLECS_update_s": 25e-6, "BESS_controller_sample_s": 25e-6,
        "UPS_controller_sample_s": 25e-6, "channels": 67,
        "topology": "r14 layout-isolation schematic with two electrically separate subsystems: (1) 20 kV utility + Thevenin impedance + Phase 2 grid-following BESS module + 20/0.4 kV service transformer + LV load; (2) standalone UPS bench with its own 400 V source, averaged constant-impedance rectifier interface, UPS inverter, and critical load. No UPS input power is drawn from the campus LV bus.",
        "BESS_controller_class": "grid-following Phase 2 module current control",
        "GFM_claim": False, "UPS_source_node_mapping": "SRC_A/B/C -> UPS_SOURCE_A/B/C; GRID_A/B/C -> UPS_BREAKER_OUT_A/B/C; RECT_A/B/C -> UPS_RECTIFIER_A/B/C; GRID_N -> UPS_GRID_N. Mapping is injective and preserves series source impedance and breaker nodes.", "parameters": parameters,
        "UPS_scale_factor": 12.0, "UPS_output_active_limit_MW": 2.784375,
        "UPS_battery_Ah_scaled_from_bench": 982.8,
        "UPS_nominal_energy_design_assumption_MWh": 0.6875,
        "UPS_battery_energy_cross_check": "Not reconciled: C-script OCV is 600+125*SOC V; report energy using integrated OCV/SOC curve, not 750 V DC-link times Ah.",
        "UPS_rectifier_interface": "Per-phase breaker-controlled constant-impedance unity-PF equivalent supplied from the UPS bench's separate 400 V source, not from the campus LV bus. Measured branch phase voltages and known conductances drive averaged DC rectifier power; independent branch-current traces are retained for V-I cross-checking. This is not a controlled PFC or semiconductor rectifier model.",
        "UPS_rectifier_base_input_resistance_per_phase_ohm": r_base,
        "UPS_rectifier_GPU_input_resistance_per_phase_ohm": r_gpu,
        "BESS_state_allocation_correction": "Phase 2 C-script STATE_COUNT is 14 while the copied PLECS CScript declared 13 discrete states. r3 changes only NumDiscStates to 14 so the existing UV_TIMER state is allocated; all control equations and physical parameters remain unchanged.",
        "orphaned_BESS_output_fanouts_pruned": pruned_result_routes,
        "utility_sag": {"residual_pu": 0.06, "start_s": 0.05, "end_s": 0.09} if scenario == 2 else None,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=VERSION_ROOT / "models")
    parser.add_argument("--duration", type=float, default=0.15)
    parser.add_argument("--scenario", choices=["normal", "sag", "both"], default="both")
    args = parser.parse_args()
    if args.duration < 0.12:
        raise ValueError("duration must be at least 0.12 s to include the UPS load step")
    scenarios = {"normal": [1], "sag": [2], "both": [1, 2]}[args.scenario]
    records = []
    for scenario in scenarios:
        label = "Normal" if scenario == 1 else "SourceSag_0p06pu_50to90ms"
        output = args.output_dir / f"Phase32_CampusCoupled_SeparateUPS_{label}_r14.slx"
        records.append(build_combined(scenario, output, args.duration))
    metadata = VERSION_ROOT / "data" / "integrated_model_build_metadata_r14_separateUPS.json"
    metadata.write_text(json.dumps(records, indent=2), encoding="utf-8")
    print(json.dumps(records, indent=2))


if __name__ == "__main__":
    main()
