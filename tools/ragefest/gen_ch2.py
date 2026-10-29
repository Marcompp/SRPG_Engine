"""Writes Ragefest's Ch2 from the hack: data/campaigns/ragefest/chapters/ragefest_2.cfg
(map, rosters) and events/ragefest_2.txt (ch2_events.txt, its commands written by hand,
filled with the hack's dialogue). From the repository's root:
    python tools/ragefest/gen_ch2.py
Needs gitignore/Ragefest.zip. Design: docs/ragefest_port.md."""
import os, re, sys
sys.path.insert(0, os.path.dirname(__file__))
import port, rom, text

HERE = os.path.dirname(__file__)
DATA = os.path.join(rom.ROOT, 'data', 'campaigns', 'ragefest', 'chapters', 'ragefest_2.cfg')
SCRIPT = os.path.join(rom.ROOT, 'events', 'ragefest_2.txt')

# FE7 terrain id -> engine key: the lair's floor, walls, pillars, and the void around it.
KEY = {0x17: '_', 0x1A: 'X', 0x1D: 'I', 0x3B: 'O'}
layout = [''.join(KEY[t] for t in row) for row in rom.map_terrain(0x08, 0xC3)]

E = lambda label, events='RagefestFinal': [port.entry(x) for x in port.groups(events)[label]]

def strip(e, *keys):
    return {k: v for k, v in e.items() if k not in keys}

# The army walks in from the entrance in the hack: here it starts on those cells. Two of
# them share one (Tabitha's and Agitha's): Agitha takes the next.
good = E('Good')
locked = {}
for e in good:
    cell = e['cell']
    while cell in locked.values():
        cell = (cell[0] + 1, cell[1])
    locked[e['name']] = cell
elaine = E('Templar')[0]
locked['Elaine'] = elaine['cell']
recruits = [strip(elaine, 'team', 'cell', 'from')]
# The witch (where she ends up after the opening) and her two Magic Seals.
witch = strip(E('Intro3')[0], 'team', 'from')
enemies = [witch] + [strip(e, 'team', 'from') for e in E('Bad')]
# Her "pet", the hack's own unit: here the army's Zinnia herself, lent to her, with the
# pet's AI (Pursue: she charges).
pet = E('Intro2')[0]
lent = {'Zinnia': {'team': 'enemy', 'cell': pet['cell'], 'ai': pet.get('ai', {}), 'spared': True}}
# For Ch1's ending, which shows the lair as a stage (its "forsha" group).
groups = {'forsha': E('Forsha', 'RagefestNeo')}

out = []
out.append('; Generated from the hack by tools/ragefest/gen_ch2.py (docs/ragefest_port.md); events:')
out.append('; events/ragefest_2.txt.')
out.append('name="Chapter 2: The Rescue"')
out.append('description="The Golden Witch\'s lair on Mt. Terror: her seals, her magic, and Zinnia, her pet now."')
out.append('layout=' + port.roster(layout))
out.append("; The hack's game over runs as turn 6 starts: 5 turns. Dahlia is the Lord; Zinnia, lent to")
out.append('; the witch, is spared (lent), so she isn\'t protected here.')
out.append('objective={"type": "boss", "boss": "Chrysanta", "turn_limit": 5, "protect": ["Iris", "Elma"]}')
out.append('prep=false')
out.append('deploy=' + port.gd(list(locked.values())))
out.append('locked=' + port.gd(locked))
out.append('recruits=' + port.roster(recruits))
out.append('enemies=' + port.roster(enemies))
out.append('lent=' + port.gd(lent))
out.append('groups={\n' + ',\n'.join('\t"%s": %s' % (n, port.roster(es, '\t\t').replace('\n]', '\n\t]'))
                                     for n, es in groups.items()) + '\n}')
open(DATA, 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')
print('wrote', DATA)

lines = []
for line in open(os.path.join(HERE, 'ch2_events.txt'), encoding='utf-8'):
    m = re.match(r'^(\s*)\{\{([0-9A-F]+)(?::([^}]+))?\}\}\s*$', line)
    if m:
        lines += [m.group(1) + l for l in text.convert(int(m.group(2), 16), m.group(3)) if not l.startswith('#')]
    else:
        lines.append(line.rstrip('\n'))
open(SCRIPT, 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
print('wrote', SCRIPT)
