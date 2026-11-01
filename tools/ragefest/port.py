"""Ragefest port: FE7 units, classes and items as engine roster entries. The conversion
rules: docs/ragefest_port.md (stats, classes, items)."""
import re
from rom import EVENTS, character as _char, fe_class as _cls

# EA character names -> (character id, engine name, gender)
CHARS = {
    'Dahlia': (0x03, 'Dahlia', 'female'), 'Iris': (0x21, 'Iris', 'female'), 'Zinnia': (0x1C, 'Zinnia', 'female'),
    'Wade': (0x09, 'Wade', 'male'), 'Xavier': (0x09, 'Wade', 'male'), 'Florina_t': (0x1D, 'Tabitha', 'female'),
    'Klaus': (0x38, 'Klaus', 'male'), 'Elma': (0x34, 'Elma', 'female'), 'Landbert': (0x4D, 'Landbert', 'male'),
    'Elaine': (0x37, 'Elaine', 'female'), 'Agitha': (0x16, 'Agitha', 'female'), 'Serra': (0x11, 'Anabele', 'female'),
    'Tate': (0x1E, 'Tate', 'female'), 'Ted': (0x13, 'Ted', 'male'), 'Terry': (0x12, 'Terry', 'male'),
    'Borivoj': (0x05, 'Borivoj', 'male'), 'Justin': (0x06, 'Justin', 'male'), 'Nastasha': (0x36, 'Nastasha', 'female'),
    'Hale': (0x26, 'Hale', 'male'), 'Sasori': (0x24, 'Sasori', 'male'), 'Farina': (0x1F, 'Sheeva', 'female'),
    'Nergal': (0x44, 'Chrysanta', 'female'), 'Batta': (0x87, 'Hellman', 'male'), 'Rath': (0x1C, 'Zinnia', 'female'),
    'Kishuna': (0x3B, 'Kishuna', 'male'), 'Denning': (0x3B, 'Denning', 'male'),
}
FE_CLASS = {'Mercenary': 0x0A, 'Hero': 0x0C, 'Myrmidon': 0x0E, 'Swordmaster': 0x10, 'Fighter': 0x12, 'Warrior': 0x13,
    'Knight': 0x14, 'General': 0x16, 'Archer': 0x18, 'Sniper': 0x1A, 'Monk': 0x1C, 'Cleric': 0x1D, 'Bishop': 0x1E,
    'Mage': 0x20, 'Sage': 0x22, 'Shaman': 0x24, 'Druid': 0x26, 'Cavalier': 0x28, 'Paladin': 0x2A, 'Troubadour': 0x2C,
    'Valkyrie': 0x2D, 'Nomad': 0x2E, 'NomadTrooper': 0x30, 'Cruzader': 0x31, 'PegasusKnight': 0x32, 'FalcoKnight': 0x33,
    'Soldier': 0x38, 'Brigand': 0x39, 'Pirate': 0x3A, 'Berserker': 0x3B, 'Thief': 0x3C, 'Assassin': 0x3E, 'MagicSeal': 0x43}
ITEMS = {'IronSword': 'Iron Sword', 'SteelSword': 'Steel Sword', 'SilverSword': 'Silver Sword', 'IronBlade': 'Iron Greatsword',
    'SteelBlade': 'Steel Greatsword', 'WoDao': 'Shotel', 'KillingEdge': 'Killing Edge', 'LightBrand': 'Prism Blade',
    '0x0E': 'Armorpiercer', '0x13': 'Horsecleaver', 'Lancereaver': 'Breaker Sword', 'IronLance': 'Iron Spear',
    'IronSpear': 'Iron Spear', 'SteelLance': 'Steel Spear', 'SteelSpear': 'Steel Spear', 'SlimSpear': 'Light Spear',
    'HeavySpear': 'Heavy Spear', 'ShortSpear': 'Short Spear', 'Spear': 'War Spear', 'KillerLance': 'Killer Spear',
    '0x1B': 'Pike', 'Axereaver': 'Breaker Spear', 'AxeReaver': 'Breaker Spear', 'Javelin': 'Javelin', 'IronAxe': 'Iron Axe',
    'SteelAxe': 'Steel Axe', 'HandAxe': 'Hatchet', 'KillerAxe': 'Killer Axe', 'BraveAxe': 'Double Axe', 'Tomahawk': 'Tomahawk',
    'IronBow': 'Iron Bow', 'SteelBow': 'Steel Bow', 'SilverBow': 'Silver Bow', 'KillerBow': 'Killer Bow', 'ShortBow': 'Short Bow',
    'Longbow': 'Gaiden Bow', 'Vulnerary': 'Potion', 'Elixir': 'Elixir', 'PureWater': 'Holy Water', 'DoorKey': 'Chest Key',
    'ChestKey': 'Chest Key', 'IronRune': 'Iron Rune'}
SPELLS = {'Fire': 'Fire', 'Thunder': 'Thunder', 'Lightning': 'Radiance', 'Shine': 'Sunburst', 'Aureola': 'Minerva',
    'Flux': 'Shadow Bolt', 'Nosferatu': 'Leech', 'Eclipse': 'Equinox', 'Fenrir': 'Gold Storm', 'Gespenst': 'Wraithcall',
    'Ereshkigal': 'Anarchy', 'Heal': 'Heal', 'Mend': 'Mend', 'Physic': 'Far Heal'}
TYPES = {'Iron Sword': 'sword', 'Steel Sword': 'sword', 'Silver Sword': 'sword', 'Iron Greatsword': 'sword',
    'Steel Greatsword': 'sword', 'Shotel': 'sword', 'Killing Edge': 'sword', 'Prism Blade': 'sword', 'Armorpiercer': 'sword',
    'Horsecleaver': 'sword', 'Breaker Sword': 'sword', 'Iron Spear': 'spear', 'Steel Spear': 'spear', 'Light Spear': 'spear',
    'Heavy Spear': 'spear', 'Short Spear': 'spear', 'War Spear': 'spear', 'Killer Spear': 'spear', 'Pike': 'spear',
    'Breaker Spear': 'spear', 'Javelin': 'spear', 'Iron Axe': 'axe', 'Steel Axe': 'axe', 'Hatchet': 'axe', 'Killer Axe': 'axe',
    'Double Axe': 'axe', 'Tomahawk': 'axe', 'Iron Bow': 'bow', 'Steel Bow': 'bow', 'Silver Bow': 'bow', 'Killer Bow': 'bow',
    'Short Bow': 'bow', 'Gaiden Bow': 'bow'}
MOUNT_STATS = ['str', 'int', 'dex', 'agi', 'lck', 'def']
MOUNT_LEVEL_CAP = 10  # Mounts.LEVEL_CAP
# The named characters' colors, read off their portraits in the hack (matched through
# the ROM's portrait table, character table +6), so they look the same every game.
COLORS = {
    'Dahlia': {'skin': 'pale', 'hair': 'silver', 'eye': 'blue'},
    'Iris': {'skin': 'peach', 'hair': 'black', 'eye': 'green'},
    'Zinnia': {'skin': 'peach', 'hair': 'black', 'eye': 'green'},
    'Wade': {'skin': 'peach', 'hair': 'blonde', 'eye': 'brown'},
    'Tabitha': {'skin': 'peach', 'hair': 'leaf', 'eye': 'violet'},
    'Klaus': {'skin': 'peach', 'hair': 'brown', 'eye': 'brown'},
    'Elma': {'skin': 'peach', 'hair': 'golden', 'eye': 'blue'},
    'Landbert': {'skin': 'peach', 'hair': 'autumn', 'eye': 'brown'},
    'Elaine': {'skin': 'peach', 'hair': 'blonde', 'eye': 'teal'},
    'Agitha': {'skin': 'pale', 'hair': 'pine', 'eye': 'violet'},
    'Anabele': {'skin': 'pale', 'hair': 'grey', 'eye': 'blue'},
    'Tate': {'skin': 'peach', 'hair': 'leaf', 'eye': 'green'},
    'Ted': {'skin': 'peach', 'hair': 'blonde', 'eye': 'grey'},
    'Terry': {'skin': 'peach', 'hair': 'brown', 'eye': 'brown'},
    'Borivoj': {'skin': 'tan', 'hair': 'brown', 'eye': 'brown'},
    'Justin': {'skin': 'peach', 'hair': 'blue', 'eye': 'blue'},
    'Nastasha': {'skin': 'peach', 'hair': 'blonde', 'eye': 'brown'},
    'Hale': {'skin': 'peach', 'hair': 'black', 'eye': 'black'},
    'Sasori': {'skin': 'peach', 'hair': 'black', 'eye': 'brown'},
    'Sheeva': {'skin': 'pale', 'hair': 'teal', 'eye': 'green'},
    'Chrysanta': {'skin': 'peach', 'hair': 'lilac', 'eye': 'red'},
    'Hellman': {'skin': 'peach', 'hair': 'grey', 'eye': 'brown'},
}
# The named riders' steeds, the same every game (generics' are rolled).
STEEDS = {
    'Sheeva': {'name': 'Tempest', 'gender': 'female', 'colors': {'fur': 'white', 'mane': 'grey', 'eye': 'black', 'hoof': 'grey'}},
    'Tate': {'name': 'Gossamer', 'gender': 'female', 'colors': {'fur': 'white', 'mane': 'flaxen', 'eye': 'blue', 'hoof': 'tan'}},
    'Tabitha': {'name': 'Clover', 'gender': 'male', 'colors': {'fur': 'grey', 'mane': 'white', 'eye': 'brown', 'hoof': 'tan'}},
    'Hellman': {'name': 'Dreadnought', 'gender': 'male', 'colors': {'fur': 'black', 'mane': 'black', 'eye': 'black', 'hoof': 'black'}},
    'Elma': {'name': 'Regalia', 'gender': 'female', 'colors': {'fur': 'white', 'mane': 'flaxen', 'eye': 'blue', 'hoof': 'grey'}},
    'Elaine': {'name': 'Vigil', 'gender': 'male', 'colors': {'fur': 'grey', 'mane': 'white', 'eye': 'brown', 'hoof': 'grey'}},
}
# Changes to a character's converted entry, by engine name: what the conversion gets
# wrong (Hale, a sorcerer, has FE7 Res 0, a -6 personal base, so 8 MP), changes from the
# hack (2026-11-01: Terry's STR 9; Anabele's Heal, not Mend, with Healer), the skills
# standing in for the hack's own mechanics (docs/events.md, Skills), and the cast's
# personal skills (docs/ragefest_port.md).
OVERRIDES = {'Hale': {'mp': 30, 'learned': ['Blood Magic'], 'skills': ['Remote Casting']},
             'Dahlia': {'skills': ['Pristine']}, 'Wade': {'skills': ["Lady's Man"]},
             'Tabitha': {'skills': ['Forgettable']}, 'Agitha': {'skills': ['Precognition']},
             'Nastasha': {'skills': ['Getaway']}, 'Elaine': {'skills': ['Spellbreaker']},
             'Iris': {'skills': ['Pragmatist']}, 'Tate': {'skills': ['Golden Lance']},
             'Sasori': {'int': 14, 'skills': ['Far Shot'], 'learned': ['Precision'], 'spells': ['Radiance']},
             'Anabele': {'skills': ['Second Wind'], 'learned': ['Healer'], 'spells': ['Heal']},
             'Terry': {'str': 9, 'skills': ['Cornered']},
             'Landbert': {'skills': ['Pompous']},
             'Zinnia': {'skills': ['Eager']}, 'Klaus': {'skills': ['Unbreakable']},
             'Elma': {'skills': ['Reckless Devotion']},
             'Ted': {'skills': ['Oblivious']}, 'Justin': {'skills': ['Cold Feet']},
             'Borivoj': {'skills': ['Battle Turner']},
             'Chrysanta': {'skills': ['Seal Ward', 'Physical Immunity']},
             'Denning': {'skills': ['Magic Seal']}, 'Kishuna': {'skills': ['Magic Seal']}}

# Starting inventories changed from the hack's (2026-10-30): {name: (item -> replacement,
# items added first, items added last)}. Staves go first, as the casters' weapon.
INVENTORY = {'Sasori': ({'Prism Blade': 'Silver Knife'}, [], []),
             'Agitha': ({}, ['Quarterstaff'], ['Ether']), 'Anabele': ({}, ['Quarterstaff'], ['Ether']),
             'Terry': ({}, ['Quarterstaff'], []), 'Ted': ({}, [], ['Ether'])}

# Units that are casters as well as fighters, lore-wise (2026-10-30): Sasori, a mage
# as much as an assassin. They convert as both (see unit()).
HYBRIDS = {'Sasori'}

def engine_class(fe, weapons, has_spells):
    """FE7 class id -> (engine foot class, mount species or None, mounted class override or None)."""
    base = fe & ~1 if fe not in (0x1C, 0x1D, 0x30, 0x31) else fe
    first = weapons[0] if weapons else ''
    if base in (0x0A, 0x0E): return 'Swordsman', None, None
    if base == 0x0C: return 'Vanguard', None, None
    if base == 0x10: return 'Swordmaster', None, None
    if fe == 0x13: return 'Huntsman', None, None
    if fe == 0x12: return 'Axeman', None, None
    if base == 0x14: return 'Guard', None, None
    if base == 0x16: return 'Juggernaut', None, None
    if base == 0x18: return 'Archer', None, None
    if base == 0x1A: return 'Marksman', None, None
    if fe in (0x1C, 0x1D): return 'Cleric', None, None
    if base == 0x1E: return 'Chaplain', None, None
    if base == 0x20: return 'Mage', None, None
    if base == 0x22: return 'Wizard', None, None
    if base == 0x24: return 'Occultist', None, None
    if base == 0x26: return 'Warlock', None, None
    if base == 0x28: return ('Swordsman' if first == 'sword' else 'Footman'), 'Horse', None
    if base == 0x2A:
        if first == 'axe': return 'Berserker', 'Horse', 'Cataphract'
        return ('Swordmaster' if first == 'sword' else 'Hoplite'), 'Horse', 'Chevalier'
    if fe == 0x2C: return 'Cleric', 'Horse', None
    if fe == 0x2D: return 'Sorcerer', 'Horse', 'Spellknight'
    if base == 0x2E: return 'Archer', 'Horse', None
    if fe == 0x30: return 'Marksman', 'Horse', 'Sagittary'
    if fe == 0x31: return 'Chaplain', 'Horse', 'Paladin'
    if fe == 0x32: return 'Footman', 'Pegasus', None
    if fe == 0x33: return 'Hoplite', 'Pegasus', 'Whitewing'
    if fe == 0x38: return 'Footman', None, None
    if fe == 0x39: return 'Brute', None, None
    if fe == 0x3A: return 'Corsair', None, None
    if fe == 0x3B: return 'Berserker', None, None
    if base == 0x3C: return 'Rogue', None, None
    if fe == 0x3E: return 'Assassin', None, None
    if fe == 0x43: return 'Occultist', None, None
    raise ValueError(hex(fe))

RIDDEN = {('Swordsman', 'Horse'): 'Gallant', ('Footman', 'Horse'): 'Jouster', ('Archer', 'Horse'): 'Outrider',
          ('Cleric', 'Horse'): 'Wayfarer', ('Footman', 'Pegasus'): 'Flier'}

def shown_class(e):
    """The class a roster entry ends up as (mounted ones too)."""
    if 'mounts' in e:
        return list(e['mounts'].values())[0]
    if 'mount' in e:
        return RIDDEN[(e['class'], e['mount']['species'])]
    return e['class']

def unit(char_id, fe_class, level, autolevel, fe_items, name=None, gender=None):
    """A roster entry (no cell) for FE7 character `char_id` as class `fe_class` at `level`."""
    cb, mov, cg, ranks = _cls(fe_class)
    pb, pg = _char(char_id)
    keys = ['hp', 'pow', 'skl', 'spd', 'def', 'res']
    v = {k: cb[i] + pb[i] for i, k in enumerate(keys)}
    v['lck'] = pb[6]
    growth = dict(zip(['hp', 'pow', 'skl', 'spd', 'def', 'res', 'lck'], (cg if autolevel else pg)))
    if autolevel:
        for k in growth:
            v[k] += round(growth[k] * (level - 1) / 100)
    items, spells = [], []
    for it in fe_items:
        if it in ('0x00', ''):
            continue
        if it in SPELLS:
            spells.append(SPELLS[it])
        else:
            items.append(ITEMS[it])
    caster = bool(set(ranks) & {4, 5, 6, 7}) or bool(spells)
    weapons = [TYPES[i] for i in items if i in TYPES]
    foot, species, override = engine_class(fe_class, weapons, bool(spells))
    # Pow goes to STR, to INT for casters; a hybrid (HYBRIDS) gets both, and a caster's MP.
    physical = not caster or name in HYBRIDS
    magic = caster or name in HYBRIDS
    st = {'hp': v['hp'], 'str': v['pow'] if physical else 1, 'int': v['pow'] if magic else 0, 'dex': v['skl'],
          'agi': v['spd'], 'lck': v['lck'], 'def': v['def'], 'mp': max(0, v['res']) + (8 if magic else 0), 'mov': mov}
    gr = {'hp': growth['hp'], 'str': growth['pow'] if physical else 0, 'int': growth['pow'] if magic else 0,
          'dex': growth['skl'], 'agi': growth['spd'], 'lck': growth['lck'], 'def': growth['def'],
          'mp': growth['res'] + (10 if magic else 0)}
    e = {}
    if name: e['name'] = name
    e['class'] = foot
    if species:
        # Mounted, a stat is the rider's half plus the mount's (docs/mounts.md): the
        # rider keeps the FE7 value, its mount (at its level, up to a steed's cap) the
        # rest, so the two add up to the FE7 value.
        mount_stats = {}
        for k in MOUNT_STATS:
            v = max(0, st[k])
            mount_stats[k] = v - v // 2
        e['mount'] = {'species': species, 'level': min(level, MOUNT_LEVEL_CAP), 'stats': mount_stats, **STEEDS.get(name, {})}
        if override:
            e['mounts'] = {species: override}
    e['lv'] = level
    for k in ['hp', 'str', 'int', 'dex', 'agi', 'lck', 'def', 'mp', 'mov']:
        e[k] = max(0, st[k])
    if name in COLORS: e['colors'] = COLORS[name]
    for k, v in OVERRIDES.get(name, {}).items():
        e[k] = v
    swaps, first, last = INVENTORY.get(name, ({}, [], []))
    e['items'] = first + [swaps.get(i, i) for i in items] + last
    if spells: e.setdefault('spells', spells)
    e['growths'] = gr
    # FE7's female class variants (odd ids), and pegasus riders, are female.
    if gender or species == 'Pegasus' or fe_class & 1 and fe_class not in (0x13, 0x1D, 0x2D, 0x31):
        e['gender'] = gender or 'female'
    return e

# The hack's AI macros (Events/RageDefinitions.txt). Its Pursue, [0x00,0x02,0x02,0x00],
# goes after foes and attacks them: the engine's charge (its "pursuer" never attacks).
AI = {'NoAI': {}, 'AttackInRange': {'preset': 'ambusher'}, 'BossAI': {'preset': 'boss'}, 'Pursue': {},
      'BreakWall': {}, 'StealChests': {'preset': 'thief'}}

UNIT_RE = re.compile(r'^UNIT (\S+) (\S+) (\S+) Level\((\d+),(\w+),(\w+)\) \[(\d+),(\d+)\] \[(\d+),(\d+)\] \[([^\]]*)\]\s*(.*)$')

def groups(event_file):
    """{label: [parsed UNIT lines]} from one of the hack's EA event files (rom.EVENTS)."""
    out, label = {}, None
    for line in EVENTS[event_file].splitlines():
        line = line.strip()
        m = re.match(r'^(\w+):$', line)
        if m:
            label = m.group(1); continue
        m = UNIT_RE.match(line)
        if m and label:
            out.setdefault(label, []).append(m.groups())
    return out

def entry(g, team_map={'Ally': 'player', 'NPC': 'ally', 'Enemy': 'enemy'}):
    name, cl, leader, lv, side, auto, x, y, tx, ty, items, ai = g
    fe = int(cl, 16) if cl.startswith('0x') else FE_CLASS[cl]
    its = [i.strip() for i in items.split(',') if i.strip()]
    if name in CHARS:
        cid, ename, gender = CHARS[name]
        e = unit(cid, fe, int(lv), auto == 'True', its, ename, gender)
    else:
        cid = int(name, 16)
        e = unit(cid, fe, int(lv), auto == 'True', its)
        e = {'name': shown_class(e), 'generic': True, **e}
    e['team'] = team_map[side]
    ai = ai.strip()
    if ai in AI and AI[ai]:
        e['ai'] = dict(AI[ai])
    elif ai.startswith('[0x03,0x0C'):
        e['ai'] = {'preset': 'turret'}
    # Only the hack's BreakWall units break walls and doors.
    if ai != 'BreakWall' and e['team'] != 'player':
        e.setdefault('ai', {})['breaks'] = False
    e['cell'] = (int(tx), int(ty))
    if (int(x), int(y)) != (int(tx), int(ty)):
        e['from'] = (int(x), int(y))
    return e

def gd(v, indent=0):
    """A Godot ConfigFile value."""
    if isinstance(v, tuple):
        return 'Vector2i(%d, %d)' % v
    if isinstance(v, bool):
        return 'true' if v else 'false'
    if isinstance(v, (int, float)):
        return str(v)
    if isinstance(v, str):
        return '"%s"' % v
    if isinstance(v, list):
        return '[' + ', '.join(gd(x) for x in v) + ']'
    if isinstance(v, dict):
        return '{' + ', '.join('"%s": %s' % (k, gd(x)) for k, x in v.items()) + '}'
    raise TypeError(v)

def roster(entries, pad='\t'):
    return '[\n' + ',\n'.join(pad + gd(e) for e in entries) + '\n]'
