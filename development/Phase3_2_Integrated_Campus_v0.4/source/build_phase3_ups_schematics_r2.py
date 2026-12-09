"""Build additive native PLECS Blockset SLX models for a representative UPS module.

The upstream rectifier and battery DC/DC are averaged power interfaces. The
rectifier AC interface has 5 mOhm per-phase source resistance and omits series
grid inductance to avoid an ideal controlled-current-source/state dependency.
The inverter is selectable as averaged or six-device PWM switching. The models
are module-level studies and do not imply site or hardware validation.
"""
from __future__ import annotations

import argparse
import base64
import collections
import json
import math
import re
import struct
import zipfile
import zlib
from pathlib import Path


WORK = Path(__file__).resolve().parent
ROOT = WORK.parent
ROOT_XML = "simulink/systems/system_root.xml"
MASK = re.compile(rb'(<MaskParameter Name="PLECSData"[^>]*>.*?<Value>)([A-Za-z0-9/+=]+)(</Value>)', re.S)
SCOPES = {
    "Converter phase currents (A)": "UPS grid phase currents (A)",
    "DC link voltage (V)": "UPS DC-link voltage (V)",
    "Battery current (A)": "UPS battery current (A)",
    "PCC phase voltages (V)": "Critical-load phase voltages (V)",
    "Battery SOC Scope": "UPS battery SOC",
    "Protection trip latch": "UPS protection trip",
    "Active command (W)": "Critical-load power command (W)",
    "Bridge pole voltages (V)": "UPS inverter pole voltages (V)",
    "Utility phase voltages (V)": "UPS utility phase voltages (V)",
    "Breaker close command": "UPS utility breaker state",
    "PWM gate commands": "UPS inverter PWM gate commands",
    "Ideal bridge voltage commands (V)": "UPS inverter phase currents (A)",
    "Ideal bridge DC current (A)": "UPS DC port currents (A)",
}


class Circuit:
    def __init__(self):
        self.components: list[str] = []
        self.net: dict[str, list[tuple[str, int]]] = collections.defaultdict(list)
        self.signal_sources: dict[str, tuple[str, int]] = {}

    @staticmethod
    def quote(value: object) -> str:
        return " ".join(json.dumps(line, ensure_ascii=True) for line in str(value).splitlines(keepends=True)) or '""'

    def part(self, kind: str, name: str, xy: tuple[int, int], pins=(), values=None, direction="right"):
        x, y = xy
        entry = ["    Component {", f"      Type          {kind}", f"      Name          {self.quote(name)}",
                 "      Show          on", f"      Position      [{x}, {y}]", f"      Direction     {direction}",
                 "      Flipped       off", "      LabelPosition south"]
        for key, value in (values or {}).items():
            entry.extend(["      Parameter {", f"        Variable      {self.quote(key)}",
                          f"        Value         {self.quote(value)}", "        Show          off", "      }"])
        entry.append("    }")
        self.components.extend(entry)
        for terminal, node in enumerate(pins, 1):
            if node:
                self.net[node].append((name, terminal))
        # Record the output terminal for each signal-producing component. The
        # fanout router must not infer direction from insertion order: sinks
        # such as the feedback mux are often created before their sensors.
        outputs: tuple[int, ...] = ()
        if kind == "CScript":
            outputs = (2,) if len(pins) >= 2 else ()
        elif kind == "SignalDemux":
            outputs = tuple(range(2, len(pins) + 1))
        elif kind == "SignalMux":
            outputs = (1,) if pins else ()
        elif kind in {"Voltmeter", "Ammeter"}:
            outputs = (3,) if len(pins) >= 3 else ()
        elif kind == "From":
            outputs = (1,) if pins else ()
        for terminal in outputs:
            node = pins[terminal - 1]
            if node and node.startswith("$"):
                previous = self.signal_sources.get(node)
                if previous is not None and previous != (name, terminal):
                    raise ValueError(f"Multiple signal sources for {node}: {previous}, {(name, terminal)}")
                self.signal_sources[node] = (name, terminal)

    def source(self, name, xy, pos, neg, command):
        self.part("VoltageSource", name, xy, [pos, neg, command],
                  {"DiscretizationBehavior": 1, "StateSpaceInlining": 1}, "up")

    def ac_source(self, name, xy, pos, neg, amplitude, angular_frequency, phase):
        self.part("ACVoltageSource", name, xy, [pos, neg],
                  {"V": f"{amplitude:.17g}", "w": f"{angular_frequency:.17g}",
                   "phi": f"{phase:.17g}"}, "up")

    def current_source(self, name, xy, src, sink, command):
        self.part("CurrentSource", name, xy, [src, sink, command],
                  {"DiscretizationBehavior": 1, "StateSpaceInlining": 1}, "up")

    def voltage(self, name, xy, one, two, signal):
        self.part("Voltmeter", name, xy, [one, two, signal], direction="up")

    def current(self, name, xy, src, sink, signal):
        self.part("Ammeter", name, xy, [src, sink, signal])

    def resistance(self, name, xy, one, two, resistance):
        self.part("Resistor", name, xy, [one, two], {"R": resistance})

    def inductance(self, name, xy, one, two, inductance):
        self.part("Inductor", name, xy, [one, two], {"L": inductance, "i_init": 0})

    def capacitance(self, name, xy, one, two, capacitance):
        self.part("Capacitor", name, xy, [one, two], {"C": capacitance, "v_init": 0})

    def orient_signal_nets(self):
        """Use each real signal producer as the source of a direct branch net.

        PLECS accepts a branched signal Connection here. The generated Goto/From
        fanout elements caused PLECS Blockset to reject otherwise connected
        terminals during StartFcn compilation, so keep the signal net native
        and explicitly orient its source terminal before writing connections.
        """
        for name, pins in self.net.items():
            if not name.startswith("$") or len(pins) < 2:
                continue
            source = self.signal_sources.get(name)
            if source is None or source not in pins:
                raise ValueError(f"No identified signal source for {name}: {pins}")
            self.net[name] = [source, *(pin for pin in pins if pin != source)]

    def wires(self):
        lines: list[str] = []
        for name, pins in self.net.items():
            if len(pins) < 2:
                if name.startswith("$unused"):
                    continue
                raise ValueError(f"Unconnected PLECS terminal {name}: {pins}")
            source, terminal = pins[0]
            lines.extend(["    Connection {", f"      Type          {'Signal' if name.startswith('$') else 'Wire'}",
                          f"      SrcComponent  {self.quote(source)}", f"      SrcTerminal   {terminal}"])
            if len(pins) == 2:
                dest, index = pins[1]
                lines.extend([f"      DstComponent  {self.quote(dest)}", f"      DstTerminal   {index}"])
            else:
                for dest, index in pins[1:]:
                    lines.extend(["      Branch {", f"        DstComponent  {self.quote(dest)}",
                                  f"        DstTerminal   {index}", "      }"])
            lines.append("    }")
        return lines


def build_circuit(variant: str, ts: float, initial_soc: float,
                  debug_utility_commands: bool = False, fixed_ac_grid: bool = False,
                  output_capacitance_f: float = 0.0, damping_resistance_ohm: float = 0.0):
    switching = variant == "Switching"
    c = Circuit()
    source = (WORK / "phase3_ups_control.cscript").read_text(encoding="utf-8")
    sections_raw = re.split(r"^@@(\w+)\s*\n", source, flags=re.M)[1:]
    sections = {sections_raw[i]: sections_raw[i+1].strip() for i in range(0, len(sections_raw), 2)}
    c.part("CScript", "UPS supervisor, PWM and battery states", (425, 900), ["$Feed", "$Drive"],
           {"NumInputs": 14, "NumOutputs": 26, "NumContStates": 0, "NumDiscStates": 32,
            "NumZCSignals": 0, "DirectFeedthrough": 0, "Ts": f"{ts:.17g}",
            "Parameters": f"{ts:.17g}, {int(switching)}, {initial_soc:.17g}, 1, 0",
            "TerminalBasedSampleTimes": 1, "LangStandard": 2, "GnuExtensions": 2,
            "RuntimeCheck": 2, **sections})
    cmd_names = [f"$Cmd{k}" for k in range(26)]
    c.part("SignalDemux", "UPS supervisory commands", (600, 900), ["$Drive", *cmd_names], {"Width": 26})
    feedback = ["$Feed", "$IoutA", "$IoutB", "$IoutC", "$VoutA", "$VoutB", "$VoutC",
                "$GridVA", "$GridVB", "$GridVC", "$Vdc", "$IinvBus",
                "$GridImeasA", "$GridImeasB", "$GridImeasC"]
    c.part("SignalMux", "UPS measurements to control", (245, 900), feedback, {"Width": 14})

    # DC link, averaged rectifier DC port and battery/DC-DC equivalent.
    c.part("Capacitor", "UPS DC link capacitor 20 mF", (285, 365), ["DC+", "DC-"],
           {"C": 0.020, "v_init": 750}, "up")
    c.voltage("UPS DC-link voltage sensor", (285, 445), "DC+", "DC-", "$Vdc")
    c.current_source("Average rectifier DC output", (370, 340), "DC-", "DC+", "$Cmd9")
    c.current_source("Bidirectional battery DC-DC average port", (450, 340), "DC-", "DC+", "$Cmd10")
    c.current("UPS inverter DC-link current sensor", (510, 420), "DC+", "DC+_INV", "$IinvBus")
    c.part("Ground", "UPS DC reference", (105, 480), ["DC-"], direction="up")
    # The average voltage-source bridge has no native DC port. This controlled
    # current sink closes its active-power balance; it is zero in switching mode,
    # where the bridge's semiconductor current already provides that coupling.
    c.current_source("Averaged inverter DC power coupling", (530, 340),
                    "DC+_INV", "DC-", "$Cmd23")

    # 400 V, 50 Hz utility with per-phase source resistance and average unity-PF rectifier input.
    for k, phase in enumerate("ABC"):
        y = 120 + 125*k
        if fixed_ac_grid:
            # One normal-operation diagnostic, matching the native fixed 50 Hz grid.
            # Sag/fault cases remain on the controlled-source model until a
            # separate physical fault branch is implemented and validated.
            phases = [math.pi/2, -math.pi/6, -5*math.pi/6]
            c.ac_source(f"400 V utility phase {phase}", (120, y), f"SRC_{phase}", "GRID_N",
                        400*math.sqrt(2/3), 2*math.pi*50, phases[k])
        else:
            c.source(f"400 V utility phase {phase}", (120, y), f"SRC_{phase}", "GRID_N", f"$Cmd{16+k}")
        c.voltage(f"Utility phase {phase} voltage", (170, y+45), f"SRC_{phase}", "GRID_N", f"$GridV{phase}")
        c.resistance(f"Utility impedance R {phase}", (270, y), f"SRC_{phase}", f"RGRID_{phase}", "0.005")
        c.part("Breaker", f"UPS utility breaker {phase}", (410, y),
               [f"RGRID_{phase}", f"GRID_{phase}", "$Cmd11"],
               {"s_init": 1, "SwitchModel": 1, "f_grid": 0})
        c.current(f"UPS grid phase {phase} current", (480, y), f"GRID_{phase}", f"RECT_{phase}", f"$GridImeas{phase}")
        c.current_source(f"Average unity-PF rectifier line {phase}", (560, y), f"RECT_{phase}", "GRID_N", f"$Cmd{13+k}")

    c.part("Ground", "UPS utility neutral reference", (700, 560), ["GRID_N"], direction="up")

    # Three-phase two-level output inverter. The average model replaces only
    # the inverter bridge; the switching model retains six ideal MOSFETs/diodes.
    for k, phase in enumerate("ABC"):
        y = 585 + 145*k
        pole = f"INV_{phase}"
        if switching:
            high_gate, low_gate = f"$Cmd{2*k}", f"$Cmd{2*k+1}"
            c.part("Mosfet", f"Inverter {phase} upper MOSFET", (420, y), ["DC+_INV", pole, high_gate],
                   {"Ron": "2e-4", "s_init": 0, "thermal": "", "Rth": 0, "T_init": ""}, "up")
            c.part("Diode", f"Inverter {phase} upper diode", (440, y+35), [pole, "DC+_INV"],
                   {"Vf": "0.8", "Ron": "2e-4", "s_init": 0, "thermal": "", "Rth": 0, "T_init": ""}, "up")
            c.part("Mosfet", f"Inverter {phase} lower MOSFET", (510, y), [pole, "DC-", low_gate],
                   {"Ron": "2e-4", "s_init": 0, "thermal": "", "Rth": 0, "T_init": ""}, "up")
            c.part("Diode", f"Inverter {phase} lower diode", (530, y+35), ["DC-", pole],
                   {"Vf": "0.8", "Ron": "2e-4", "s_init": 0, "thermal": "", "Rth": 0, "T_init": ""}, "up")
        else:
            c.source(f"Averaged inverter phase {phase}", (450, y), pole, "INV_N", f"$Cmd{6+k}")
        c.resistance(f"Inverter pole numerical reference {phase}", (590, y+36), pole, "INV_N", "1e6")
        c.voltage(f"Inverter pole voltage {phase}", (635, y+50), pole, "INV_N", f"$Pole{phase}")
        c.current(f"UPS output phase {phase} current", (700, y), pole, f"RINV_{phase}", f"$Iout{phase}")
        c.resistance(f"UPS output filter R {phase}", (770, y), f"RINV_{phase}", f"LINV_{phase}", "0.005")
        c.inductance(f"UPS output filter L {phase}", (840, y), f"LINV_{phase}", f"OUT_{phase}", "250e-6")
        c.voltage(f"Critical load phase {phase} voltage", (905, y+55), f"OUT_{phase}", "OUT_N", f"$Vout{phase}")
        if output_capacitance_f > 0.0:
            if damping_resistance_ohm > 0.0:
                c.resistance(f"UPS output filter damping R {phase}", (940, y+100),
                             f"OUT_{phase}", f"CFILT_{phase}", f"{damping_resistance_ohm:.17g}")
                cap_node = f"CFILT_{phase}"
            else:
                cap_node = f"OUT_{phase}"
            c.capacitance(f"UPS output filter C {phase}", (1010, y+100),
                          cap_node, "OUT_N", f"{output_capacitance_f:.17g}")

        # 200 kW, 0.99 PF base load plus a breaker-controlled 47.5 kW synthetic
        # GPU increment. Values are per-phase wye equivalents at 400 V LL.
        c.part("Breaker", f"Critical base-load enable {phase}", (990, y),
               [f"OUT_{phase}", f"BASE_SW_{phase}", "$Cmd12"],
               {"s_init": 0, "SwitchModel": 1, "f_grid": 0})
        c.resistance(f"Critical IT and auxiliary base R {phase}", (1060, y),
                     f"BASE_SW_{phase}", f"BASE_R_{phase}", "0.78408000000000")
        c.inductance(f"Critical IT and auxiliary base L {phase}", (1130, y),
                     f"BASE_R_{phase}", "OUT_N", "0.00035563283110969")
        c.part("Breaker", f"Synthetic GPU load step {phase}", (990, y+70),
               [f"OUT_{phase}", f"STEP_{phase}", "$Cmd25"],
               {"s_init": 0, "SwitchModel": 1, "f_grid": 0})
        c.resistance(f"Synthetic GPU increment R {phase}", (1060, y+70), f"STEP_{phase}", f"STEP_R_{phase}", "3.3013894736842")
        c.inductance(f"Synthetic GPU increment L {phase}", (1130, y+70), f"STEP_R_{phase}", "OUT_N", "0.0014974013941461")

    # A three-leg inverter feeding a balanced three-wire wye load has a
    # floating neutral. Grounding INV_N or OUT_N to the DC reference creates a
    # zero-sequence path during switching and can produce large common-mode
    # current that a dq limiter cannot represent. Keep only high-value
    # numerical references to DC-; these are not protective-earth bonds.
    c.resistance("UPS inverter neutral numerical reference", (1220, 900), "INV_N", "DC-", "1e6")
    c.resistance("Output neutral DC reference", (1380, 900), "OUT_N", "DC-", "1e6")

    # Keep every C-Script output terminated in each selectable topology. The
    # unused set is routed to a named native PLECS scope for visual inspection.
    if switching:
        c.part("SignalMux", "Averaged voltage command monitor mux", (1410, 990),
               ["$AvgMonitor", "$Cmd6", "$Cmd7", "$Cmd8"], {"Width": 3})
        c.part("Scope", "Averaged voltage command monitor", (1490, 990), ["$AvgMonitor"])
    else:
        c.part("SignalMux", "PWM gate monitor mux", (1410, 990),
               ["$GateMonitor", "$Cmd0", "$Cmd1", "$Cmd2", "$Cmd3", "$Cmd4", "$Cmd5"],
               {"Width": 6})
        c.part("Scope", "PWM gate monitor", (1490, 990), ["$GateMonitor"])
    if fixed_ac_grid:
        c.part("SignalMux", "Utility voltage command diagnostic mux", (1410, 1050),
               ["$UtilityCommandMonitor", "$Cmd16", "$Cmd17", "$Cmd18"], {"Width": 3})
        c.part("Scope", "Utility voltage source commands diagnostic", (1490, 1050),
               ["$UtilityCommandMonitor"])

    # Export utility currents from the native PLECS ammeters, not the C-script
    # current-source commands. This ties reported current and energy metrics to
    # the electrical network solution.
    channels = ["$GridImeasA", "$GridImeasB", "$GridImeasC", "$Vdc", "$Cmd19", "$VoutA", "$VoutB", "$VoutC",
                "$Cmd20", "$Cmd21", "$Cmd22", "$PoleA", "$PoleB", "$PoleC", "$GridVA", "$GridVB",
                "$GridVC", "$Cmd11", "$Cmd0", "$Cmd1", "$Cmd2", "$Cmd3", "$Cmd4", "$Cmd5",
                "$IoutA", "$IoutB", "$IoutC", "$Cmd9", "$Cmd10", "$Cmd24"]
    if debug_utility_commands:
        # Diagnostic-only replacement for the first three PWM channels. The
        # averaged case has no active gate drive; keep measured utility phase
        # feedback on channels 15:17 and expose C-Script source commands on
        # channels 19:21 to identify whether the zero-voltage fault is routing
        # or electrical topology. Do not use this diagnostic model for results.
        channels[18:21] = ["$Cmd16", "$Cmd17", "$Cmd18"]
    c.part("SignalMux", "Named UPS result channels", (1030, 1000), ["$Results", *channels], {"Width": 30})
    c.part("Output", "Out1", (1210, 1000), ["$Results"], {"Index": 1, "Width": -1})
    c.orient_signal_nets()
    return c


def build(seed: Path, output: Path, variant: str, initial_soc: float,
          debug_utility_commands: bool = False, fixed_ac_grid: bool = False,
          output_capacitance_f: float = 0.0, damping_resistance_ohm: float = 0.0):
    if output.exists():
        raise FileExistsError(f"Refusing to overwrite an existing model: {output}")
    # The discrete PLECS seed has a fixed 2.5 us base step; align controller,
    # carrier and Simulink fixed grid to that native step (25 steps per PWM period).
    ts = 25e-6 if variant == "Averaged" else 2.5e-6
    switching = int(variant == "Switching")
    with zipfile.ZipFile(seed) as src:
        root = src.read(ROOT_XML)
        match = MASK.search(root)
        if not match:
            raise RuntimeError(f"PLECSData mask not found in {seed}")
        header = zlib.decompress(base64.b64decode(match.group(2))[4:]).decode()
        header = header.split("  Schematic {", 1)[0]
        c = build_circuit(variant, ts, initial_soc, debug_utility_commands, fixed_ac_grid,
                          output_capacitance_f, damping_resistance_ohm)
        zoom = 0.38 if switching else 0.55
        lines = ["  Schematic {", "    Location      [0, 30; 1530, 1050]", f"    ZoomFactor    {zoom}",
                 "    SliderPosition [0, 0]", "    ShowBrowser   off", "    BrowserWidth  100",
                 *c.components, *c.wires(), "  }", "}"]
        payload = (header + "\n".join(lines) + "\n").encode()
        packed = base64.b64encode(struct.pack(">I", len(payload)) + zlib.compress(payload, 9))
        root = MASK.sub(lambda m: m.group(1) + packed + m.group(3), root, count=1)
        root = root.replace(b"Phase2NativeRaw", b"Phase3UPSRaw")
        demux_old = b"[3 1 1 3 1 1 1 3 3 1 6 3 1]"
        # The final scope groups all three logged DC-port currents. The former
        # width of one left the rectifier and battery DC current channels
        # unassigned and made the 30-wide PLECS output vector invalid.
        demux_new = b"[3 1 1 3 1 1 1 3 3 1 6 3 3]"
        if root.count(demux_old) != 1:
            raise RuntimeError("Unexpected top-level channel demux layout in seed SLX")
        root = root.replace(demux_old, demux_new, 1)
        position_old = b"[350, 331, 360, 759]"
        position_new = position_old
        if root.count(position_old) != 1:
            raise RuntimeError("Unexpected top-level channel demux position in seed SLX")
        root = root.replace(position_old, position_new, 1)
        for old, new in SCOPES.items():
            root = root.replace(old.encode(), new.encode())
        output.parent.mkdir(parents=True, exist_ok=True)
        temporary = output.with_suffix(".slx.part")
        with zipfile.ZipFile(temporary, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=5) as dst:
            for name in src.namelist():
                dst.writestr(name, root if name == ROOT_XML else src.read(name))
    temporary.replace(output)
    return {"file": str(output), "variant": variant, "sample_s": ts,
            "initial_soc": initial_soc, "default_fault_mode": 1,
            "topology": "averaged unity-PF rectifier + averaged battery DC/DC + " +
            ("six-MOSFET inverter" if switching else "averaged three-phase inverter"),
            "output_filter_L_H_per_phase": 250e-6,
            "output_filter_C_F_per_phase": output_capacitance_f,
            "output_filter_damping_R_ohm_per_phase": damping_resistance_ohm,
            "channels": 30, "scope_count": 14 if fixed_ac_grid else 13}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "10_Phase3_Models" / "PLECS_UPS")
    parser.add_argument("--initial-soc", type=float, default=0.80)
    parser.add_argument("--debug-utility-commands", action="store_true",
                        help="For diagnosis only, replace three gate channels with commanded utility phase voltages.")
    parser.add_argument("--fixed-ac-grid-diagnostic", action="store_true",
                        help="For normal-operation diagnosis only, replace utility controlled sources with fixed 50 Hz AC sources.")
    parser.add_argument("--output-capacitance-uF", type=float, default=0.0,
                        help="Add a per-phase series-damped shunt output capacitor; zero preserves the L-only topology.")
    parser.add_argument("--damping-resistance", type=float, default=0.0,
                        help="Per-phase series damping resistance for the optional output capacitor.")
    args = parser.parse_args()
    if not 0.20 <= args.initial_soc <= 0.90:
        raise ValueError("Initial SOC must be inside the model's declared 0.20 to 0.90 range")
    if args.output_capacitance_uF < 0 or args.damping_resistance < 0:
        raise ValueError("Output filter capacitance and damping resistance must be nonnegative")
    if args.damping_resistance > 0 and args.output_capacitance_uF == 0:
        raise ValueError("A damping resistor requires a nonzero output filter capacitor")
    averaged_seed = WORK / "Phase2_PLECS_Averaged.slx"
    switching_seed = WORK / "switching_discrete_2p5us" / "Phase2_PLECS_Switching.slx"
    models = [
        build(averaged_seed, args.output / "Phase3_PLECS_Online_UPS_Averaged.slx", "Averaged", args.initial_soc,
              args.debug_utility_commands, args.fixed_ac_grid_diagnostic,
              args.output_capacitance_uF*1e-6, args.damping_resistance),
        build(switching_seed, args.output / "Phase3_PLECS_Online_UPS_Switching.slx", "Switching", args.initial_soc,
              args.debug_utility_commands, args.fixed_ac_grid_diagnostic,
              args.output_capacitance_uF*1e-6, args.damping_resistance),
    ]
    (args.output / "build_metadata.json").write_text(json.dumps(models, indent=2), encoding="utf-8")
    for item in models:
        print(f"Built {item['variant']} model: {item['file']}")


if __name__ == "__main__":
    main()
