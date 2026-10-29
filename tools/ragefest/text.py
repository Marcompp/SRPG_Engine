"""The hack's dialogue as event-script lines (scripts/event_script.gd), lightly edited
(docs/ragefest_port.md): FE7's portrait codes become @enter / @exit and speakers, its
two-line boxes join into sentences, clear typos are fixed.
Run alone, it prints text entries: python tools/ragefest/text.py 815 816"""
import os, sys, re
sys.path.insert(0, os.path.dirname(__file__))
import rom

FACES = {0x16: 'Dahlia', 0x37: 'Iris', 0x2E: 'Zinnia', 0x2F: 'Zinnia', 0x28: 'Wade', 0x33: 'Tabitha', 0x35: 'Tate',
    0x40: 'Sheeva', 0x38: 'Ted', 0x45: 'Terry', 0x47: 'Klaus', 0x46: 'Elma', 0x6A: 'Landbert', 0x2D: 'Elaine',
    0x3C: 'Agitha', 0x3E: 'Anabele', 0x24: 'Borivoj', 0x41: 'Hale', 0x25: 'Nastasha', 0xA9: 'Moneyman', 0x88: 'Hellman',
    0x2C: 'Justin', 0x21: 'Sasori', 0x5F: 'Chrysanta',
    0x36: 'Iris', 0xAB: 'Innkeeper',
    0xA6: 'Chasmyr Soldier', 0xA8: 'Jabrolt Soldier', 0xAD: 'Villager', 0xAF: 'Waitress'}
# A second unit with the same generic face in one scene.
SECOND = {0xA6: 'Chasmyr Recruit', 0xA8: 'Jabrolt Guard'}
# A face the hack got wrong, by text id: {face: who it is}. Zinnia's battle quote for
# Dahlia (0x856) loads Iris's face for Dahlia's lines.
FACE_FIX = {0x856: {0x37: 'Dahlia'}}
# Faces that never speak: the visiting unit's own (0xFF), and a silent one.
SILENT = {0xFF, 0x48}
# FE7's [Move...] codes (80 xx): the slot code the face goes to.
MOVES = {0x0A: 8, 0x0B: 9, 0x0C: 10, 0x0D: 11, 0x0E: 12, 0x0F: 13, 0x10: 8, 0x11: 13}
SLOTS = {8: 'far_left', 9: 'mid_left', 10: 'left', 11: 'right', 12: 'mid_right', 13: 'far_right', 14: 'far_left', 15: 'far_right'}
TYPOS = [('worst than', 'worse than'), ('mercecaries', 'mercenaries'), ('scounting', 'scouting'),
    ('definitelly', 'definitely'), ('marshing', 'marching'), ('tolarate', 'tolerate'), ('hijinxs', 'hijinks'),
    ('circunstances', 'circumstances'), ('exemple', 'example'), ('embarass', 'embarrass'), ('That mean we', 'That means we'),
    ('Mt Terror', 'Mt. Terror'), ('Weird gal..', 'Weird gal...'), ('realised', 'realized'), ('kingdon', 'kingdom'),
    ('insuferably', 'insufferably'), ('unfased', 'unfazed'), ('luckly', 'luckily'), ('fough enemies', 'fought enemies'),
    ('they cold not', 'they could not'), ('Did hear or see', 'Did you hear or see'), ('inkeep', 'innkeep'),
    ('I totally was here to rob', "I totally wasn't here to rob"), ('I mean it not like', "I mean, it's not like")]

# FE7's death quotes the hack kept name FE7's people: who they mean here, by text id.
FE7_NAMES = {0x7D3: [('Lord Pent...', 'Terry...'), ("I'm not a worthy student", "I'm not a worthy explorer")],
             0x7F7: [('Oh, Prince...Zephiel...', 'Oh, Zinnia...')],
             0x7E6: [('Harken...', 'Klaus...')]}
# Faces from FE7 that only speak in those quotes (Ninian, calling for Nils): their lines go.
DROPPED = {0x02}


def tidy(t):
    for a, b in TYPOS:
        t = t.replace(a, b)
    return t

def convert(i, speaker=None):
    """Script lines for text `i`; `speaker`: who speaks before any face (a text that continues another)."""
    b = rom.text(i)
    if b is None:
        return ['# 0x%X: not the hack\'s text' % i]
    out, slots, cur, buf, k = [], {}, speaker, '', 0
    def flush():
        nonlocal buf
        t = re.sub(r'\s+', ' ', buf).strip()
        if t and cur != '':
            out.append(('S', cur, t))
        buf = ''
    cur_slot = None
    while k < len(b):
        c = b[k]
        if 8 <= c <= 15 or c == 0x10:
            # A bare 10 loads into the slot last picked (a battle quote's: right).
            slot = c if c != 0x10 else (cur_slot if cur_slot is not None else 11)
            cur_slot = slot
            flush()
            j = k + 1 if c != 0x10 else k
            if j < len(b) and b[j] == 0x10:
                face = b[j + 1]
                if face in SILENT:
                    k = j + 3; continue
                if face in DROPPED:
                    # Its lines go: '' marks the slot, and the speaker, as dropped.
                    slots[slot] = ''
                    cur = ''
                    k = j + 3; continue
                name = FACE_FIX.get(i, {}).get(face) or FACES.get(face, 'Face%02X' % face)
                if name in slots.values() and face in SECOND:
                    name = SECOND[face]
                slots[slot] = name
                out.append(('E', name, SLOTS[slot]))
                cur = name; k = j + 3; continue
            if j < len(b) and b[j] == 0x11:
                if slots.get(slot):
                    out.append(('X', slots[slot]))
                slots.pop(slot, None)
                k = j + 1; cur = None; continue
            cur = slots.get(slot, cur) if slot in slots else cur; k += 1; continue
        if c == 0x11:
            # A bare 11 clears the face of the slot last picked.
            flush()
            if slots.get(cur_slot):
                out.append(('X', slots[cur_slot]))
            slots.pop(cur_slot, None)
            cur = None; k += 1; continue
        if c == 0x80:
            # 80 0A-11: the speaker's face moves to another slot (FE7's [MoveFarLeft]...).
            to = MOVES.get(b[k + 1]) if k + 1 < len(b) else None
            if to is not None and cur_slot in slots and to != cur_slot:
                flush()
                name = slots.pop(cur_slot)
                slots[to] = name
                out.append(('M', name, SLOTS[to]))
                cur_slot = to
            k += 2; continue
        if c == 0x03:
            flush(); k += 1; continue
        if c in (0x01, 0x02):
            buf += ' '; k += 1; continue
        if c < 0x20 or c >= 0x7F:
            k += 1; continue
        buf += chr(c); k += 1
    flush()
    # The text's end clears the faces still up (FE7's REMA).
    for name in slots.values():
        if name:
            out.append(('X', name))
    # A face cleared and loaded again later in the text stays up instead (FE7's battle
    # quotes close and reopen faces at each turn of the talk).
    later = set()
    for n in range(len(out) - 1, -1, -1):
        if out[n][0] == 'E':
            later.add(out[n][1])
        elif out[n][0] == 'X' and out[n][1] in later:
            out[n] = ('skip',)
    out = [item for item in out if item[0] != 'skip']
    # Join a line to the one before when the speaker's sentence carries on across boxes.
    merged = []
    for item in out:
        if item[0] == 'S' and merged and merged[-1][0] == 'S' and merged[-1][1] == item[1] \
                and not re.search(r'[.!?~)"\']$', merged[-1][2]):
            sep = '' if re.match(r'^[,.;:!?-]', item[2]) else ' '
            merged[-1] = ('S', item[1], merged[-1][2] + sep + item[2])
        else:
            merged.append(item)
    lines = []
    for item in merged:
        if item[0] == 'E':
            lines.append('@enter %s, %s' % (item[1], item[2]))
        elif item[0] == 'X':
            lines.append('@exit %s' % item[1])
        elif item[0] == 'M':
            lines.append('@shift %s, %s' % (item[1], item[2]))
        elif item[1]:
            said = tidy(item[2])
            for a, b2 in FE7_NAMES.get(i, []):
                said = said.replace(a, b2)
            lines.append('%s: %s' % (item[1], said))
        else:
            lines.append('@narrate %s' % tidy(item[2]))
    return lines

if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    for a in sys.argv[1:]:
        i = int(a, 16)
        print('### 0x%X' % i)
        print('\n'.join(convert(i)))
