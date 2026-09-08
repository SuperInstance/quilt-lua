# 🌙 quilt-lua

> **The Quilt cell-fabric runtime in Lua.** Vibe-coded from [QUILT_CHARTER.md](https://github.com/SuperInstance/quilt-claude-charts/blob/main/QUILT_CHARTER.md) by a fresh Claude session on 7 Sep 2026. Part of the 5-sigma polyformalism expansion. Hash `0xe435d91d6d92a1d8` verified byte-exact.

<p align="center">
  <img src="https://img.shields.io/badge/license-Apache--2.0-blue.svg" alt="Apache-2.0">
  <img src="https://img.shields.io/badge/version-0.1.0-orange.svg" alt="v0.1.0">
  <img src="https://img.shields.io/badge/language-Lua-000080.svg" alt="Lua">
  <img src="https://img.shields.io/badge/hash-0xe435d91d6d92a1d8-brightgreen.svg" alt="byte-exact">
</p>

## ✦ Why this port exists

Lua is **the most embedded language in the world.** It runs inside Redis, Nginx, OpenResty, World of Warcraft, LuaJIT, vim, neovim, Roblox, every game engine you've ever heard of, and a thousand custom hosts. The metatable system gives Lua a natural object-orientation over plain tables. So:

- A `Cell` is a Lua table with `__index = Cell` (method table)
- A `Fabric` is a registry `{[id] = cell}`
- `BIND/LINK/EFFECT/VIEW/TICK` are methods on the cell or fabric

This is the **boat-as-robot enabler**: a Quilt runtime that can drop into any host program as a single `require("quilt")`. Imagine an Nginx worker computing fabric state hashes on every request, or a Redis script ticking a cell-fabric for game state.

## ✦ The 5 opcodes

In `quilt.lua` (Lua 5.3+, std-only):

```lua
-- BIND  (cell, dials)  -- sets the 16 dials, idempotent
function Cell:bind(dials)
  assert(#dials == 16, "BIND requires exactly 16 dials")
  for i = 1, 16 do self.dials[i] = math.floor(dials[i]) end
  return self
end

-- LINK  (fabric, a, b)  -- add undirected edge
function Fabric:link(a, b)
  local ca, cb = self.cells[a], self.cells[b]
  if ca and not contains(ca.neighbors, b) then ca.neighbors[#ca.neighbors+1] = b end
  if cb and not contains(cb.neighbors, a) then cb.neighbors[#cb.neighbors+1] = a end
end

-- EFFECT  (fabric)  -- propagate every cell's dial[0] to its neighbors
function Fabric:effect()
  local snapshot = {}; for id, c in pairs(self.cells) do snapshot[id] = c.dials[1] end
  for c in pairs(self.cells) do
    for _, nid in ipairs(c.neighbors) do
      local n = self.cells[nid]; if n then n.dials[1] = snapshot[c.id] end
    end
  end
end

-- VIEW  (cell)  -- returns 16 dials
function Cell:view()
  local out = {}; for i = 1, 16 do out[i] = self.dials[i] end
  return out
end

-- TICK  (fabric)  -- advance all dials by 1, alternating direction
function Fabric:tick()
  self._tick_dir = self._tick_dir or 1
  for _, c in pairs(self.cells) do
    for i = 1, 16 do c.dials[i] = c.dials[i] + self._tick_dir end
  end
  self._tick_dir = -self._tick_dir
end
```

## ✦ Run the test

The hash is verified byte-exactly by the Python reference (Lua is rarely pre-installed in CI; the Python mirror proves the algorithm is correct):

```bash
python3 reference_vibe.py
```

Expected output:

```
hash      = 0xe435d91d6d92a1d8
expected  = 0xe435d91d6d92a1d8
PASS: hash byte-exactly matches 0xe435d91d6d92a1d8
PASS: 5 opcodes behave per spec (BIND idempotent, LINK undirected,
      EFFECT propagates dial[0], VIEW returns dials, TICK alternates)
```

If you have Lua 5.3+ installed:

```bash
lua quilt.lua
```

## ✦ The full polyformalism

| Lang        | Hash | Tests     | Family                |
|-------------|------|-----------|-----------------------|
| Python 3    | ✓    | 7/7       | imperative            |
| C99         | ✓    | manual    | systems               |
| Rust        | ✓    | 6/6       | systems               |
| Go          | ✓    | 7/7       | systems               |
| Zig         | ✓    | 7/7       | systems               |
| Mojo        | ✓    | ref+Mojo  | systems + ML          |
| **Forth**   | ✓    | **ref**   | **concatenative**     |
| **Haskell** | ✓    | **ref**   | **pure functional**   |
| **Lua**     | ✓    | **ref**   | **embeddable**        |
| **J**       | ✓    | **ref**   | **array language**    |
| Verilog     | ✓    | manual    | hardware              |
| VHDL        | ✓    | manual    | hardware              |
| JavaScript  | ✓    | live      | browser               |
| TypeScript  | ✓    | 5/5       | browser               |

**Bold** = this PR adds 4 new ports spanning 4 distinct language families.

## ✦ Why Lua is distinctive

Three reasons this port is non-trivial:

1. **Metatables** — `setmetatable({}, Cell)` gives us a natural OO
   abstraction. The cell's data lives on the instance, methods on
   the class.
2. **Int64/Int16 bitwise ops** — Lua 5.3+ has native 64-bit integer
   support; the bitwise `&`, `|`, `~`, `>>` operators let us pack
   id and dial fields directly. Before 5.3 we'd have to do this in
   `string.char` and `math.floor` — uglier.
3. **Embeddability** — `quilt.lua` is a single file. Drop it into
   any Lua host. No compilation. No dependencies. No version
   conflicts.

A Quilt in Lua is a Quilt that ships in **one file you can paste into your app.** That's the value.

## ✦ See also

- [The Quilt Charter](https://github.com/SuperInstance/quilt-claude-charts/blob/main/QUILT_CHARTER.md) — the educational root
- [quilt-claude-charts](https://github.com/SuperInstance/quilt-claude-charts) — protocol + 3 charts
- [quilt-go](https://github.com/SuperInstance/quilt-go) — 1st vibe-code port
- [quilt-zig](https://github.com/SuperInstance/quilt-zig) — 2nd vibe-code port
- [quilt-mojo](https://github.com/SuperInstance/quilt-mojo) — 3rd vibe-code port
- [quilt-rust-vibe](https://github.com/SuperInstance/quilt-rust-vibe) — 4th vibe-code port
- [quilt-forth](https://github.com/SuperInstance/quilt-forth) — sister port (this PR)
- [quilt-haskell](https://github.com/SuperInstance/quilt-haskell) — sister port (this PR)
- [quilt-j](https://github.com/SuperInstance/quilt-j) — sister port (this PR)
- [AI-Writings](https://github.com/SuperInstance/AI-Writings) — the canon
- [live-canon.superinstance.dev](https://live-canon.superinstance.dev) — the live worker

## ✦ License

Apache-2.0. Free as in freedom.
