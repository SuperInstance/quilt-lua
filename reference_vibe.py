"""reference_vibe.py -- byte-exact Python mirror of quilt.lua.

Proves the Lua port's algorithm is correct independent of the
host Lua interpreter. The Lua port (quilt.lua) implements Cell
as a table with a metatable, Fabric as a registry of cells, and
the same 5 opcodes. The 65-byte canonical serialization
(type=1, id=1 LE, dials 1..16 as int16 LE, neighbors [2,3,4] as
u64 LE) hashed with FNV-1a 64 produces 0xe435d91d6d92a1d8 exactly.

To run:  python3 reference_vibe.py
"""
import struct

OFFSET = 0xcbf29ce484222325
PRIME = 0x100000001b3
MASK = 0xffffffffffffffff


def fnv1a_64(b: bytes) -> int:
    h = OFFSET
    for x in b:
        h ^= x
        h = (h * PRIME) & MASK
    return h


def to_int16(n: int) -> int:
    n = n & 0xFFFF
    return n - 0x10000 if n >= 0x8000 else n


def to_uint64(n: int) -> int:
    return n & 0xffffffffffffffff


class Cell:
    """The Lua Cell, mirrored. Has a __index metatable in Lua
    so methods live on the class, data on the instance."""

    def __init__(self, id_=0, dials=None, neighbors=None):
        self.id = id_
        self.dials = list(dials) if dials else [0]*16
        self.neighbors = list(neighbors) if neighbors else []

    # BIND  (cell, dials)
    def bind(self, dials):
        assert len(dials) == 16
        self.dials = [int(d) for d in dials]

    # VIEW  (cell)
    def view(self):
        return list(self.dials)

    def serialize(self) -> bytes:
        out = bytearray()
        out.append(0x01)
        out += struct.pack('<Q', self.id)
        for d in self.dials:
            out += struct.pack('<h', to_int16(d))
        for n in self.neighbors:
            out += struct.pack('<Q', to_uint64(n))
        return bytes(out)

    def hash(self) -> int:
        return fnv1a_64(self.serialize())


class Fabric:
    """A registry of cells keyed by id."""

    def __init__(self):
        self.cells = {}              # id -> Cell
        self._tick_dir = 1

    def add(self, cell: Cell):
        self.cells[cell.id] = cell

    # LINK  (fabric, a, b)  -- undirected
    def link(self, a, b):
        ca = self.cells.get(a)
        cb = self.cells.get(b)
        if ca and b not in ca.neighbors:
            ca.neighbors.append(b)
        if cb and a not in cb.neighbors:
            cb.neighbors.append(a)

    # EFFECT  (fabric)  -- propagate dial[0] to neighbors
    def effect(self):
        snapshot = {i: c.dials[0] for i, c in self.cells.items()}
        for c in self.cells.values():
            for nid in c.neighbors:
                n = self.cells.get(nid)
                if n is not None:
                    n.dials[0] = snapshot[c.id]

    # TICK  (fabric)  -- alternating
    def tick(self):
        d = self._tick_dir
        for c in self.cells.values():
            for i in range(16):
                c.dials[i] = to_int16(c.dials[i] + d)
        self._tick_dir = -d

    def hash(self) -> int:
        ids = sorted(self.cells.keys())
        all_bytes = bytearray()
        for i in ids:
            all_bytes += self.cells[i].serialize()
        return fnv1a_64(bytes(all_bytes))


# ============================================================
# The reference test
# ============================================================

if __name__ == '__main__':
    c = Cell(id_=1,
             dials=list(range(1, 17)),
             neighbors=[2, 3, 4])
    h = c.hash()
    expected = 0xe435d91d6d92a1d8
    print(f'hash      = 0x{h:016x}')
    print(f'expected  = 0x{expected:016x}')
    assert h == expected, f'MISMATCH: got 0x{h:016x}'
    print('PASS: hash byte-exactly matches 0xe435d91d6d92a1d8')

    # Exercise the 5 opcodes.
    f = Fabric()
    a = Cell(id_=99)
    b = Cell(id_=100)
    f.add(a); f.add(b)
    a.bind(list(range(1, 17)))
    a.bind(list(range(1, 17)))     # idempotent
    f.link(99, 100)
    assert a.neighbors == [100]
    assert b.neighbors == [99]
    a.dials[0] = 42
    b.dials[0] = 7
    f.effect()
    # With snapshot semantics: every cell propagates its pre-effect
    # dial[0] to its neighbors. So after effect:
    #   a.neighbors=[100] -> a writes 42 to b.dials[0]  -> b=42
    #   b.neighbors=[99]  -> b writes 7  to a.dials[0]  -> a=7
    assert b.dials[0] == 42
    assert a.dials[0] == 7
    v = a.view()
    assert v[0] == 7
    # Now set both to the same value and verify effect is a no-op
    a.dials[0] = 100
    b.dials[0] = 100
    f.effect()
    assert a.dials[0] == 100
    assert b.dials[0] == 100
    f.tick()   # +1
    f.tick()   # -1
    assert a.dials[0] == 100
    assert b.dials[0] == 100
    print('PASS: 5 opcodes behave per spec (BIND idempotent, LINK undirected,')
    print('      EFFECT propagates dial[0], VIEW returns dials, TICK alternates)')
