"""Writes Ragefest's Ch1 from the hack: data/campaigns/ragefest/chapters/ragefest_1.cfg
(map, rosters, waves, objects) and events/ragefest_1.txt (ch1_events.txt, its commands
written by hand, filled with the hack's dialogue). From the repository's root:
    python tools/ragefest/gen_ch1.py
Needs gitignore/Ragefest.zip. Design: docs/ragefest_port.md."""
import os, re, sys
sys.path.insert(0, os.path.dirname(__file__))
import port, rom, text

HERE = os.path.dirname(__file__)
DATA = os.path.join(rom.ROOT, 'data', 'campaigns', 'ragefest', 'chapters', 'ragefest_1.cfg')
SCRIPT = os.path.join(rom.ROOT, 'events', 'ragefest_1.txt')

# FE7 terrain id -> engine key (docs/ragefest_port.md, Terrain). The castle gate is a Gate.
KEY = {0x01: '.', 0x05: 'H', 0x06: '.', 0x07: '.', 0x08: '.', 0x0A: 'T', 0x0C: 'F', 0x11: 'h', 0x17: '_', 0x1A: 'X',
       0x1B: 'x', 0x1D: 'I', 0x1E: '+', 0x1F: 'K', 0x21: '_', 0x2D: 's', 0x3F: 'X'}
layout = [[KEY[t] for t in row] for row in rom.map_terrain(0x04, 0x0C)]
for gate in [(10, 13), (11, 13)]:
    layout[gate[1]][gate[0]] = 'G'
layout = [''.join(r) for r in layout]

g = port.groups('RagefestNeo')
E = lambda label: [port.entry(x) for x in g[label]]

def strip(e, *keys):
    return {k: v for k, v in e.items() if k not in keys}

# The mercenaries: the army, on their own cells (no prep screen).
good = E('Good')
recruits = [strip(e, 'team', 'cell', 'from') for e in good]
locked = {e['name']: e['cell'] for e in good}
allies = [strip(e, 'team', 'from') for e in E('Lan')]

event_units = {}
for label in ['Crux', 'Hire', 'Teller', 'Longheal', 'Nast', 'Falcon', 'Brot1']:
    for e in E(label):
        # Agitha warps in where she stands (WarpIn), the others walk in.
        event_units[e['name']] = strip(e, 'from') if label == 'Teller' else e
groups = {}
for label in ['Bad', 'Wad', 'Pegn', 'Pal', 'Trai1', 'Walb', 'Explore', 'Uncloth', 'Remn', 'Crim', 'Brot2', 'Shev', 'Gaid',
              'Corr', 'Cava', 'Dour', 'Ref', 'Ref2', 'Star', 'Uper', 'Supe', 'Fina', 'Trai2', 'Ambs', 'Chas', 'Witc1',
              'Witc2', 'Forsha', 'Dooor']:
    # The witch warps in where she stands.
    groups[label.lower()] = [strip(e, 'from') for e in E(label)] if label.startswith('Witc') else E(label)

objects = [
    {'type': 'village', 'cell': (5, 16)}, {'type': 'village', 'cell': (15, 17)}, {'type': 'village', 'cell': (6, 20)},
    {'type': 'village', 'cell': (17, 4)},
    {'type': 'shop', 'cell': (14, 20), 'stock': ['Lethal Sword', 'Lethal Axe', 'Hatchet', 'Lethal Spear', 'Javelin', 'Gaiden Bow']},
    {'type': 'shop', 'cell': (13, 18), 'stock': ['Spark Book', 'Sunburst Book', 'Leech Book', 'Heal Book', 'Greater Heal Book',
                                                 'Holy Water', 'Potion']},
    {'type': 'chest', 'cell': (14, 0), 'item': 'Equinox Book'},
    {'type': 'chest', 'cell': (15, 9), 'item': 'Warding Charm'},
    # The hack's chest at (19, 3) is off the map: its Trollstick goes in the (0, 23) one.
    {'type': 'chest', 'cell': (0, 23), 'item': 'Trollstick'},
]

out = []
out.append('; Generated from the hack by tools/ragefest/gen_ch1.py (docs/ragefest_port.md); events:')
out.append('; events/ragefest_1.txt.')
out.append('name="Chapter 1: The Siege"')
out.append('description="Hired to hold a castle gate, the Flower Mercs are stuck outside it when the siege begins."')
out.append('layout=' + port.roster(layout))
out.append("; The hack's ending runs as turn 25 starts: survive 24 turns. The waves come later,")
out.append("; so an empty map isn't a win.")
out.append('; Losing any of the Flower Mercs, the queen or her knight loses the chapter (the mercenaries have no Lord).')
out.append('objective={"type": "survive", "turns": 24, "rout": false, "protect": ["Dahlia", "Iris", "Zinnia", "Elma", "Klaus"]}')
out.append('prep=false')
out.append("; The castle doors hardly break: no one bothers but thieves, who open them.")
out.append('tile_hp={"+": 999}')
out.append('deploy=' + port.gd([locked[n] for n in locked]))
out.append('locked=' + port.gd(locked))
out.append('recruits=' + port.roster(recruits))
out.append('allies=' + port.roster(allies))
out.append('objects=' + port.roster(objects))
out.append('; The castle gate opens when Landbert falls.')
out.append('tile_changes={"gate_open": [{"cell": Vector2i(10, 13), "terrain": "_"}, {"cell": Vector2i(11, 13), "terrain": "_"}]}')
out.append('event_units={\n' + ',\n'.join('\t"%s": %s' % (n, port.gd(e)) for n, e in event_units.items()) + '\n}')
out.append('groups={\n' + ',\n'.join('\t"%s": %s' % (n, port.roster(es, '\t\t').replace('\n]', '\n\t]'))
                                     for n, es in groups.items()) + '\n}')
open(DATA, 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')
print('wrote', DATA)

# The event script: the template's commands, each {{text id}} (or {{text id:Speaker}}, a
# text that carries on someone's lines) filled with that text.
lines = []
for line in open(os.path.join(HERE, 'ch1_events.txt'), encoding='utf-8'):
    m = re.match(r'^(\s*)\{\{([0-9A-F]+)(?::([^}]+))?\}\}\s*$', line)
    if m:
        lines += [m.group(1) + l for l in text.convert(int(m.group(2), 16), m.group(3)) if not l.startswith('#')]
    else:
        lines.append(line.rstrip('\n'))
open(SCRIPT, 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
print('wrote', SCRIPT)
