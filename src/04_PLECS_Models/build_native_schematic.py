"""Generate the two Phase 2 PLECS circuit schematics inside a one-output SLX shell.

The shell supplies the vendor S-function, callbacks and native Simulink port.
Each model circuit, connection and control source is generated here.
"""

import argparse
import base64
import collections
import json
import math
import re
import struct
import zlib
import zipfile
from pathlib import Path


ROOT_XML = "simulink/systems/system_root.xml"
MASK = re.compile(rb'(<MaskParameter Name="PLECSData"[^>]*>.*?<Value>)([A-Za-z0-9/+=]+)(</Value>)', re.S)
WORKSPACE = Path(__file__).resolve().parent
CONTROLLER = 'Module controller and protection'
PORTS = [
    'IA', 'IB', 'IC', 'Vdc', 'Ibat', 'PCC A', 'PCC B', 'PCC C',
    'SOC', 'Trip', 'Power reference', 'Pole A', 'Pole B', 'Pole C',
    'Grid A', 'Grid B', 'Grid C', 'Breaker command',
    'Gate A high', 'Gate A low', 'Gate B high', 'Gate B low', 'Gate C high', 'Gate C low',
    'Ideal average A', 'Ideal average B', 'Ideal average C', 'Ideal average DC current',
]


def quote(value):
    return ' '.join(json.dumps(line, ensure_ascii=True) for line in str(value).splitlines(keepends=True)) or '""'


class Circuit:
    def __init__(self, spacing=1):
        self.components = []
        self.net = collections.defaultdict(list)
        self.spacing = spacing

    def part(self, kind, name, xy, pins=(), values=None, direction='right'):
        x, y = (self.spacing * coordinate for coordinate in xy)
        entry = ['    Component {', f'      Type          {kind}', f'      Name          {quote(name)}',
                 '      Show          on', f'      Position      [{x}, {y}]',
                 f'      Direction     {direction}', '      Flipped       off', '      LabelPosition south']
        for key, value in (values or {}).items():
            entry.extend(['      Parameter {', f'        Variable      {quote(key)}',
                          f'        Value         {quote(value)}', '        Show          off', '      }'])
        entry.append('    }')
        self.components.extend(entry)
        for terminal, node in enumerate(pins, 1):
            if node:
                self.net[node].append((name, terminal))

    def source(self, name, xy, pos, neg, command):
        self.part('VoltageSource', name, xy, [pos, neg, command],
                  {'DiscretizationBehavior': 1, 'StateSpaceInlining': 1}, 'up')

    def voltage(self, name, xy, pos, neg, signal):
        self.part('Voltmeter', name, xy, [pos, neg, signal], direction='up')

    def current(self, name, xy, src, sink, signal):
        self.part('Ammeter', name, xy, [src, sink, signal])

    def resistance(self, name, xy, one, two, resistance):
        self.part('Resistor', name, xy, [one, two], {'R': resistance})

    def inductance(self, name, xy, one, two, inductance):
        self.part('Inductor', name, xy, [one, two], {'L': inductance, 'i_init': 0})

    def transformer(self, name, xy, one, two, three, four, turns):
        self.part('Transformer', name, xy, [one, two, three, four],
                  {'Windings': '[1 1]', 'n': turns, 'Polarity': '+', 'Lm': 'inf', 'im0': 0})

    def wire(self):
        strings = []
        for name, pins in self.net.items():
            if len(pins) < 2:
                if name.startswith('$unused'):
                    continue
                raise ValueError(f'{name} has only {pins}')
            source, terminal = pins[0]
            strings.extend(['    Connection {', f"      Type          {'Signal' if name.startswith('$') else 'Wire'}",
                            f'      SrcComponent  {quote(source)}', f'      SrcTerminal   {terminal}'])
            for dest, index in pins[1:]:
                if len(pins) > 2:
                    strings.extend(['      Branch {', f'        DstComponent  {quote(dest)}',
                                    f'        DstTerminal   {index}', '      }'])
                else:
                    strings.extend([f'      DstComponent  {quote(dest)}', f'      DstTerminal   {index}'])
            strings.append('    }')
        return strings

    def split_signal_fanout(self):
        fanout = [(name, pins) for name, pins in self.net.items()
                  if name.startswith('$') and len(pins) > 2]
        for index, (name, pins) in enumerate(fanout):
            src, sinks = pins[0], pins[1:]
            tag = f'ModuleSignal{index}'
            params = {'Tag': tag, 'Visibility': 2}
            y = 870+58*index
            to = f'Signal route {index}'
            self.part('Goto', to, (80,y), values=params)
            self.net[name] = [src, (to,1)]
            for destNum, sink in enumerate(sinks):
                sender = f'Signal receive {index} {destNum}'
                self.part('From', sender, (280+180*destNum,y), values=params)
                self.net[f'$Fanout {index} {destNum}'] = [(sender,1),sink]


def model(variant):
    # The switched schematic has six extra devices and a taller control fanout.
    # Leave spare space around symbol and terminal extents.
    switching = variant==1
    c = Circuit(spacing=3 if switching else 1)
    cs = (WORKSPACE / 'native_module_control.cscript').read_text(encoding='utf-8')
    sections = dict((name, body.strip()) for name, body in zip(*[iter(re.split(r'^@@(\w+)\s*\n', cs, flags=re.M)[1:])]*2))
    ts = '1.25e-6' if variant else '2.5e-5'
    c.part('CScript', CONTROLLER, (425, 720), ['$Feed', '$Drive'],
           {'NumInputs': 8, 'NumOutputs': 18, 'NumContStates': 0, 'NumDiscStates': 13,
            'NumZCSignals': 0, 'DirectFeedthrough': 0, 'Ts': ts,
            'Parameters': f'{ts}, {variant}, 1', 'TerminalBasedSampleTimes': 1,
            'LangStandard': 2, 'GnuExtensions': 2, 'RuntimeCheck': 2, **sections})
    c.part('SignalDemux', 'Commands', (590, 720), ['$Drive', *[f'$Cmd{i}' for i in range(18)]],
           {'Width': 18})
    c.part('SignalMux', 'Current voltage feedback', (265, 720),
           ['$Feed', '$IA', '$IB', '$IC', '$Vdc', '$Ibat', '$PCC A', '$PCC B', '$PCC C'], {'Width': 8})

    c.source('Battery OCV minus RC polarization', (95, 220), 'OCV', 'DC-', '$Cmd10')
    c.resistance('Battery R0', (160, 130), 'OCV', 'Rbat', '0.010')
    c.current('Battery current sensor', (222, 130), 'Rbat', 'DC+', '$Ibat')
    c.part('Capacitor', 'DC link 60 mF', (286, 185), ['DC+', 'DC-'],
           {'C': 0.060, 'v_init': 1250}, 'up')
    c.voltage('DC link monitor', (286, 280), 'DC+', 'DC-', '$Vdc')
    c.part('Ground', 'DC reference', (95, 322), ['DC-'], direction='up')
    c.resistance('AC common mode reference', (374, 270), 'INV N', 'DC-', '1e6')
    if not switching:
        c.part('CurrentSource', 'Equivalent bridge DC power port', (334, 180),
               ['DC+', 'DC-', '$Cmd9'], {'DiscretizationBehavior': 1, 'StateSpaceInlining': 1}, 'up')

    zbase = 660**2 / 3.75e6
    load_watts = 2.5e6
    load_vars = load_watts*math.tan(math.acos(0.98))
    load_r = 20000**2/load_watts
    load_l = 20000**2/(2*math.pi*50*load_vars)
    for i, phase in enumerate('ABC'):
        y = 125 + 155 * i
        inv = f'Bridge {phase}'
        if switching:
            for leg, pins in [('high', ['DC+', inv, f'$Cmd{2*i}']),
                              ('low', [inv, 'DC-', f'$Cmd{2*i+1}'])]:
                x = 414 if leg == 'high' else 472
                c.part('Mosfet', f'{phase} {leg} MOSFET', (x,y), pins,
                       {'Ron': '2e-4', 's_init': 0, 'thermal': '', 'Rth': 0, 'T_init': ''}, 'up')
                c.part('Diode', f'{phase} {leg} reverse diode', (x+10,y+25), [pins[1],pins[0]],
                       {'Vf': '0.8', 'Ron': '2e-4', 's_init': 0, 'thermal': '', 'Rth': 0, 'T_init': ''}, 'up')
            c.resistance(f'{phase} numerical pole reference', (520,y+40), inv, 'INV N', '1e6')
        else:
            c.source(f'Equivalent {phase} AC pole', (426, y), inv, 'INV N', f'$Cmd{i+6}')
        c.voltage(f'Bridge pole {phase}', (490, y+58), inv, 'INV N', f'$Pole {phase}')
        c.current(f'Converter phase {phase} current', (555, y), inv, f'I {phase}', f'$I{phase}')
        c.resistance(f'Coupling resistance {phase}', (635, y), f'I {phase}', f'R {phase}', '0.0009')
        c.inductance(f'65 uH coupling L {phase}', (713, y), f'R {phase}', f'L {phase}', '65e-6')
        c.resistance(f'Transformer leakage R {phase}', (785, y), f'L {phase}', f'TR {phase}', f'{0.008*zbase:.17g}')
        c.inductance(f'Transformer leakage L {phase}', (860, y), f'TR {phase}', f'T {phase}',
                     f'{0.06*zbase/(2*math.pi*50):.17g}')
        c.transformer(f'660 V to 20 kV transformer {phase}', (945, y), f'T {phase}', 'INV N', f'PCC {phase}', 'MV N',
                      '[660 20000]')
        c.part('Breaker', f'MV grid breaker {phase}', (1055, y), [f'PCC {phase}', f'GRID {phase}', '$Cmd11'],
               {'s_init': 1, 'SwitchModel': 1, 'f_grid': 0})
        c.source(f'Utility 50 Hz {phase}', (1185, y), f'GRID {phase}', 'MV N', f'$Cmd{i+15}')
        c.voltage(f'MV PCC voltage {phase}', (980, y+64), f'PCC {phase}', 'MV N', f'$PCC {phase}')
        c.voltage(f'Utility source voltage {phase}', (1235, y+64), f'GRID {phase}', 'MV N', f'$Grid {phase}')
        c.resistance(f'IT and auxiliary admittance {phase}', (1350, y), f'PCC {phase}', 'MV N', f'{load_r:.17g}')
        c.inductance(f'Cooling lagging admittance {phase}', (1435, y), f'PCC {phase}', 'MV N', f'{load_l:.17g}')
    c.part('Ground', 'MV grounded star neutral', (1295, 560), ['MV N'], direction='up')

    channels = ['$IA','$IB','$IC','$Vdc','$Ibat','$PCC A','$PCC B','$PCC C',
                '$Cmd12','$Cmd13','$Cmd14','$Pole A','$Pole B','$Pole C',
                '$Grid A','$Grid B','$Grid C','$Cmd11',*[f'$Cmd{i}' for i in range(10)]]
    c.part('SignalMux', 'Named result channels', (1050, 720), ['$Results', *channels], {'Width': len(PORTS)})
    c.part('Output', 'Out1', (1170, 720), ['$Results'], {'Index': 1, 'Width': -1})

    # Output-directed signal connections use the planted component as source.
    source_names = {'Commands', CONTROLLER, 'Current voltage feedback', 'Named result channels'}
    for k, pins in c.net.items():
        if not k.startswith('$'):
            continue
        if k.startswith('$Cmd'):
            source = lambda pin: pin[0] == 'Commands'
        elif k == '$Drive':
            source = lambda pin: pin[0] == CONTROLLER
        elif k == '$Feed':
            source = lambda pin: pin[0] == 'Current voltage feedback'
        elif k == '$Results':
            source = lambda pin: pin[0] == 'Named result channels'
        else:
            source = lambda pin: pin[0] not in source_names and pin[1] == 3
        pins.sort(key=lambda pin: not source(pin))
    c.split_signal_fanout()
    return c


def build(seed, path, variant):
    with zipfile.ZipFile(seed) as src:
        root = src.read(ROOT_XML)
        match = MASK.search(root)
        header = zlib.decompress(base64.b64decode(match.group(2))[4:]).decode()
        header = header.split('  Schematic {', 1)[0]
        c = model(variant)
        zoom = 0.33 if variant==1 else 0.95
        lines = ['  Schematic {', '    Location      [0, 30; 1530, 850]', f'    ZoomFactor    {zoom}',
                 '    SliderPosition [0, 0]', '    ShowBrowser   off', '    BrowserWidth  100',
                 *c.components, *c.wire(), '  }', '}']
        payload = (header + '\n'.join(lines) + '\n').encode()
        packed = base64.b64encode(struct.pack('>I', len(payload)) + zlib.compress(payload, 9))
        root = MASK.sub(lambda m: m.group(1) + packed + m.group(3), root, count=1)
        temporary = path.with_suffix('.slx.part')
        with zipfile.ZipFile(temporary, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=5) as out:
            for name in src.namelist():
                out.writestr(name, root if name == ROOT_XML else src.read(name))
    temporary.replace(path)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--seed', type=Path, required=True,
                        help='Readable R2024b .slx with one PLECS Circuit and one signal output')
    parser.add_argument('--output', type=Path, default=WORKSPACE)
    parser.add_argument('--pwm-equivalent-only', action='store_true',
                        help='Generate the controlled-source PWM equation bench only')
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    variants = [(2, 'Phase2_PLECS_PWM_Equivalent')] if args.pwm_equivalent_only else [
        (0, 'Phase2_PLECS_Averaged'), (1, 'Phase2_PLECS_Switching')]
    for variant, name in variants:
        build(args.seed, args.output / f'{name}.slx', variant)
