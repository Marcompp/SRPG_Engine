"""The hack's dialogue as event-script lines (scripts/event_script.gd), lightly edited
(docs/ragefest_port.md): FE7's portrait codes become @enter / @exit and speakers, its
two-line boxes join into sentences, clear typos are fixed.
Run alone, it prints text entries: python tools/ragefest/text.py 815 816"""
import sys, re
import rom

FACES = {0x16: 'Dahlia', 0x37: 'Iris', 0x2E: 'Zinnia', 0x2F: 'Zinnia', 0x28: 'Wade', 0x33: 'Tabitha', 0x35: 'Tate',
    0x40: 'Sheeva', 0x38: 'Ted', 0x45: 'Terry', 0x47: 'Klaus', 0x46: 'Elma', 0x6A: 'Landbert', 0x2D: 'Elaine',
    0x3C: 'Agitha', 0x3E: 'Anabele', 0x24: 'Borivoj', 0x41: 'Hale', 0x25: 'Nastasha', 0xA9: 'Moneyman', 0x88: 'Hellman',
    0x2C: 'Justin', 0x21: 'Sasori', 0x5F: 'Chrysanta',
    0xA6: 'Chasmyr Soldier', 0xA8: 'Jabrolt Soldier', 0xAD: 'Villager', 0xAF: 'Waitress'}
# A second unit with the same generic face in one scene.
SECOND = {0xA6: 'Chasmyr Recruit', 0xA8: 'Jabrolt Guard'}
# Faces that never speak: the visiting unit's own (0xFF), and a silent one.
SILENT = {0xFF, 0x48}
SLOTS = {8: 'far_left', 9: 'mid_left', 10: 'left', 11: 'right', 12: 'mid_right', 13: 'far_right', 14: 'far_left', 15: 'far_right'}
TYPOS = [('worst than', 'worse than'), ('mercecaries', 'mercenaries'), ('scounting', 'scouting'),
    ('definitelly', 'definitely'), ('marshing', 'marching'), ('tolarate', 'tolerate'), ('hijinxs', 'hijinks'),
    ('circunstances', 'circumstances'), ('exemple', 'example'), ('embarass', 'embarrass'), ('That mean we', 'That means we'),
    ('Mt Terror', 'Mt. Terror'), ('Weird gal..', 'Weird gal...'), ('realised', 'realized'), ('kingdon', 'kingdom')]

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
        if t:
            out.append(('S', cur, t))
        buf = ''
    while k < len(b):
        c = b[k]
        if 8 <= c <= 15 or c == 0x10:
            slot = c if c != 0x10 else 11
            flush()
            j = k + 1 if c != 0x10 else k
            if j < len(b) and b[j] == 0x10:
                face = b[j + 1]
                if face in SILENT:
                    k = j + 3; continue
                name = FACES.get(face, 'Face%02X' % face)
                if name in slots.values() and face in SECOND:
                    name = SECOND[face]
                slots[slot] = name
                if c != 0x10:
                    out.append(('E', name, SLOTS[slot]))
                cur = name; k = j + 3; continue
            if j < len(b) and b[j] == 0x11:
                if slot in slots:
                    out.append(('X', slots.pop(slot)))
                k = j + 2; cur = None; continue
            cur = slots.get(slot, cur); k += 1; continue
        if c == 0x80:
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
        out.append(('X', name))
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
        elif item[1]:
            lines.append('%s: %s' % (item[1], tidy(item[2])))
        else:
            lines.append('@narrate %s' % tidy(item[2]))
    return lines

if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    for a in sys.argv[1:]:
        i = int(a, 16)
        print('### 0x%X' % i)
        print('\n'.join(convert(i)))
