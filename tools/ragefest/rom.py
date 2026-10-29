"""Reads the Ragefest hack (gitignore/Ragefest.zip): the ROM's tables and the hack's
event files. The port's design and the ROM offsets: docs/ragefest_port.md."""
import os
import struct
import zipfile

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..', '..'))
ZIP = os.path.join(ROOT, 'gitignore', 'Ragefest.zip')

with zipfile.ZipFile(ZIP) as _z:
    ROM = _z.read('Ragefest/Ragefest.gba')
    EVENTS = {name: _z.read('Ragefest/Events/%s.txt' % name).decode('latin-1')
              for name in ('RagefestNeo', 'RagefestFinal')}

TEXT_TABLE = 0xB808AC
EVENT_TABLE = 0xC9C9C8
CHAPTERS = 0xC9A200    # 0x98 bytes each: +7 tile config, +8 map, +0xB map changes, +0x78 events
CHARACTERS = 0xBDCE18  # 0x34 bytes each
CLASSES = 0xBE015C     # 0x54 bytes each


def word(o):
    return struct.unpack('<I', ROM[o:o + 4])[0]


def pointer(index):
    """An entry of the event pointer table (maps, tile configs, map changes) as a ROM offset."""
    return word(EVENT_TABLE + 4 * index) - 0x08000000


def lz77(o):
    """GBA LZ77 data at `o`, decompressed."""
    assert ROM[o] == 0x10, hex(ROM[o])
    n = word(o) >> 8
    out = bytearray()
    o += 4
    while len(out) < n:
        flags = ROM[o]
        o += 1
        for b in range(8):
            if len(out) >= n:
                break
            if flags & (0x80 >> b):
                v = ROM[o] << 8 | ROM[o + 1]
                o += 2
                for _ in range((v >> 12) + 3):
                    out.append(out[-((v & 0xFFF) + 1)])
            else:
                out.append(ROM[o])
                o += 1
    return bytes(out)


def map_terrain(map_index, config_index):
    """A map's FE7 terrain ids, as rows."""
    m = lz77(pointer(map_index))
    terrain = lz77(pointer(config_index))[0x2000:0x2400]
    w, h = m[0], m[1]
    cells = struct.unpack('<%dH' % (w * h), m[2:2 + 2 * w * h])
    return [[terrain[cells[y * w + x] >> 2] for x in range(w)] for y in range(h)]


def character(i):
    """(personal bases HP/Pow/Skl/Spd/Def/Res/Lck/Con, growths HP/Pow/Skl/Spd/Def/Res/Lck)."""
    e = ROM[CHARACTERS + i * 0x34: CHARACTERS + (i + 1) * 0x34]
    return list(struct.unpack('<8b', e[0xC:0x14])), list(e[0x1C:0x23])


def fe_class(i):
    """(bases HP/Pow/Skl/Spd/Def/Res/Con, Mov, growths, weapon rank kinds it has)."""
    e = ROM[CLASSES + i * 0x54: CLASSES + (i + 1) * 0x54]
    return list(struct.unpack('<7b', e[0xB:0x12])), e[0x12], list(e[0x1B:0x22]), [k for k in range(8) if e[0x2C + k]]


def text(i):
    """Text entry `i`, raw bytes. FEditor stores the hack's own uncompressed (the
    pointer's high bit set); the rest are FE7's Huffman-compressed text (see _huffman),
    which the hack shows too (FE7's death quotes, with its own portraits)."""
    p = word(TEXT_TABLE + 4 * i)
    if p & 0x80000000:
        o = (p & 0x7FFFFFFF) - 0x08000000
        return ROM[o:ROM.index(b'\x00', o)]
    return _huffman(p - 0x08000000)


# FE7's text tree: its nodes' base (pointer at 0x6BC) and its root node (a pointer at the
# address that 0x6B8 points to).
_TREE = word(0x6BC) - 0x08000000
_ROOT = (word(word(0x6B8) - 0x08000000) - 0x08000000 - _TREE) // 4


def _huffman(o):
    """Decodes compressed text at `o`: bits from the low one up pick a node's first or
    second child; a node whose second half is 0xFFFF is a leaf, its first half one or
    two characters; character 0 ends the text."""
    def half(at):
        return struct.unpack('<H', ROM[at:at + 2])[0]
    out = bytearray()
    node, bit = _ROOT, 0
    while True:
        child = half(_TREE + 4 * node + 2 * ((ROM[o] >> bit) & 1))
        bit += 1
        if bit == 8:
            bit, o = 0, o + 1
        if half(_TREE + 4 * child + 2) != 0xFFFF:
            node = child
            continue
        value = half(_TREE + 4 * child)
        if value & 0xFF == 0:
            return bytes(out)
        out.append(value & 0xFF)
        if value >> 8:
            out.append(value >> 8)
        node = _ROOT
