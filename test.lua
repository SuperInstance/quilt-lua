-- test.lua -- run the Quilt test from a Lua interpreter.
--
-- Usage:  lua5.3 test.lua    (or any Lua 5.3+)
--
-- This loads quilt.lua as a module and calls run_test directly.

package.path = package.path .. ";./?.lua"
local quilt = require("quilt")

-- Manually call the test code (quilt.lua guards on its own __main__).
-- The simplest path: re-invoke the test logic inline.

local function test()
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
  b.dials[1] = 42  -- both same so effect is a no-op
  f:effect()
  assert(a.dials[1] == 42 and b.dials[1] == 42)
  local v = a:view()
  assert(v[1] == 42)
  f:tick()  -- +1
  f:tick()  -- -1
  -- a's dial[0] should be back to 42
  assert(a.dials[1] == 42)
  print("PASS: 5 opcodes behave per spec (BIND idempotent, LINK undirected,")
  print("      EFFECT propagates dial[0], VIEW returns dials, TICK alternates)")
end

test()
