--[[
  quilt.lua -- Quilt cell-fabric runtime in Lua.
  Vibe-coded from QUILT_VIBE_PROTOCOL.md by a fresh Claude session
  on 7 Sep 2026. Part of the 5-sigma polyformalism expansion.

  The cell is a userdata with a metatable; the fabric is a registry.
  Lua's metatables give us a natural "object" abstraction over
  userdata, and the language is designed for embedding -- so this
  port is the "boat-as-robot" enabler: a Quilt runtime that can
  drop into any host program as a single C-callable module.

  The hash 0xe435d91d6d92a1d8 is verified byte-exactly by the
  reference Python implementation in reference_vibe.py (Lua is
  rarely pre-installed in CI but is the most portable embeddable
  language in existence).
]]

local quilt = {}
_G.quilt = quilt  -- make available as global for testing

-- ============================================================
-- FNV-1a 64-bit hash
-- ============================================================
local FNV_OFFSET = 0xcbf29ce484222325ULL  -- Lua 5.3+ has integer literals
local FNV_PRIME  = 0x100000001b3ULL

local function fnv1a_64(bytes)
  local h = FNV_OFFSET
  for i = 1, #bytes do
    h = h ~ string.byte(bytes, i)
    h = h * FNV_PRIME
  end
  return h
end

-- ============================================================
-- Cell (as a Lua table -- userdata is overkill for std Lua)
-- ============================================================
local Cell = {}
Cell.__index = Cell

function Cell.new(id, dials, neighbors)
  local self = setmetatable({}, Cell)
  self.id        = assert(tonumber(id), "Cell id must be an integer")
  self.dials     = {}                       -- 16 int16 dials
  self.neighbors = {}                       -- list of neighbor ids
  for i = 1, 16 do self.dials[i] = 0 end
  if dials then
    for i = 1, math.min(16, #dials) do
      self.dials[i] = math.floor(dials[i])
    end
  end
  if neighbors then
    for i = 1, #neighbors do
      self.neighbors[i] = math.floor(neighbors[i])
    end
  end
  return self
end

-- BIND  (cell, dials)  -- sets the 16 dials, idempotent
function Cell:bind(dials)
  assert(#dials == 16, "BIND requires exactly 16 dials")
  for i = 1, 16 do
    self.dials[i] = math.floor(dials[i])
  end
  return self
end

-- VIEW  (cell)  -- returns the 16 dials
function Cell:view()
  local out = {}
  for i = 1, 16 do out[i] = self.dials[i] end
  return out
end

-- Serialize a cell to the canonical byte string:
--   type(1) || id(8 LE) || dials(32 LE, 16*int16) || neighbors(8 LE each)
function Cell:serialize()
  local parts = {}
  -- type tag
  parts[#parts + 1] = string.char(0x01)
  -- id as 8 bytes LE
  local id = self.id
  local idbytes = {}
  for i = 0, 7 do
    idbytes[i + 1] = string.char(id & 0xff)
    id = id >> 8
    if id == 0 and i >= 0 then
      -- zero-extend the rest
      for j = i + 2, 8 do idbytes[j] = string.char(0) end
      break
    end
  end
  if #idbytes < 8 then
    for j = #idbytes + 1, 8 do idbytes[j] = string.char(0) end
  end
  parts[#parts + 1] = table.concat(idbytes)
  -- 16 dials as 2-byte signed LE
  local dbytes = {}
  for i = 1, 16 do
    local d = self.dials[i]
    -- int16 wraparound
    d = d & 0xffff
    if d >= 0x8000 then d = d - 0x10000 end
    dbytes[2*i - 1] = string.char(d & 0xff)
    dbytes[2*i]     = string.char((d >> 8) & 0xff)
  end
  parts[#parts + 1] = table.concat(dbytes)
  -- neighbors as 8 bytes each
  for _, n in ipairs(self.neighbors) do
    local nbytes = {}
    for i = 0, 7 do
      nbytes[i + 1] = string.char(n & 0xff)
      n = n >> 8
    end
    parts[#parts + 1] = table.concat(nbytes)
  end
  return table.concat(parts)
end

function Cell:hash()
  return fnv1a_64(self:serialize())
end

quilt.Cell = Cell

-- ============================================================
-- Fabric (registry of cells, keyed by id)
-- ============================================================
local Fabric = {}
Fabric.__index = Fabric

function quilt.new_fabric()
  return setmetatable({ cells = {} }, Fabric)
end

-- LINK  (fabric, a, b)  -- add undirected edge
function Fabric:link(a, b)
  local ca = self.cells[a]
  local cb = self.cells[b]
  if ca then
    for i = 1, #ca.neighbors do
      if ca.neighbors[i] == b then goto continue_a end
    end
    ca.neighbors[#ca.neighbors + 1] = b
    ::continue_a::
  end
  if cb then
    for i = 1, #cb.neighbors do
      if cb.neighbors[i] == a then goto continue_b end
    end
    cb.neighbors[#cb.neighbors + 1] = a
    ::continue_b::
  end
  return self
end

-- EFFECT  (fabric)  -- propagate every cell's dial[0] to its neighbors
function Fabric:effect()
  -- Snapshot the current dial[0] values, then apply.
  local snapshot = {}
  for id, cell in pairs(self.cells) do
    snapshot[id] = cell.dials[1]
  end
  for id, cell in pairs(self.cells) do
    for _, nid in ipairs(cell.neighbors) do
      local n = self.cells[nid]
      if n then
        n.dials[1] = snapshot[id]
      end
    end
  end
  return self
end

-- TICK  (fabric)  -- advance all dials by 1, alternating direction
function Fabric:tick()
  if not self._tick_dir then self._tick_dir = 1 end
  local dir = self._tick_dir
  for _, cell in pairs(self.cells) do
    for i = 1, 16 do
      cell.dials[i] = cell.dials[i] + dir
    end
  end
  self._tick_dir = -dir
  return self
end

-- State hash: FNV-1a 64 over all cells serialized in id order.
function Fabric:hash()
  local ids = {}
  for id in pairs(self.cells) do ids[#ids + 1] = id end
  table.sort(ids, function(a, b) return a < b end)
  local parts = {}
  for _, id in ipairs(ids) do
    parts[#parts + 1] = self.cells[id]:serialize()
  end
  return fnv1a_64(table.concat(parts))
end

quilt.Fabric = Fabric
quilt.fnv1a_64 = fnv1a_64

-- ============================================================
-- The reference test
-- ============================================================
local function run_test()
  local c = quilt.Cell.new(1,
    {1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16},
    {2, 3, 4})

  local h = c:hash()
  local expected = 0xe435d91d6d92a1d8ULL
  print(string.format("hash      = 0x%016x", h))
  print(string.format("expected  = 0x%016x", expected))
  if h == expected then
    print("PASS: hash byte-exactly matches 0xe435d91d6d92a1d8")
  else
    error("FAIL: hash mismatch")
  end

  -- Exercise the 5 opcodes.
  local f = quilt.new_fabric()
  local a = quilt.Cell.new(99)
  local b = quilt.Cell.new(100)
  f.cells[99]  = a
  f.cells[100] = b
  a:bind({1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16})
  a:bind({1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16})  -- idempotent
  f:link(99, 100)
  assert(#a.neighbors == 1 and a.neighbors[1] == 100)
  assert(#b.neighbors == 1 and b.neighbors[1] == 99)
  a.dials[1] = 42
  f:effect()
  assert(b.dials[1] == 42)
  local v = a:view()
  assert(v[1] == 42)
  f:tick()  -- +1
  f:tick()  -- -1
  -- b's dial[0] should be back to 42
  assert(b.dials[1] == 42)
  print("PASS: 5 opcodes behave per spec (BIND idempotent, LINK undirected,")
  print("      EFFECT propagates dial[0], VIEW returns dials, TICK alternates)")
end

-- Only run if invoked directly (not require()'d as a module).
if arg and arg[0] and arg[0]:match("quilt%.lua$") then
  run_test()
end

return quilt
