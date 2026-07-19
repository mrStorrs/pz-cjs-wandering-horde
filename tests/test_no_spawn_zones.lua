local savedData = {}

ModData = {
    getOrCreate = function(key)
        savedData[key] = savedData[key] or {}
        return savedData[key]
    end,
}

dofile("42/media/lua/shared/CJS_WanderingHorde_NoSpawnZones.lua")

local Zones = CJSWanderingHorde.NoSpawnZones

local firstIndex, first = Zones.add(20, 40, 10, 30)
assert(firstIndex == 1)
assert(first.minX == 10 and first.maxX == 20)
assert(first.minY == 30 and first.maxY == 40)
assert(Zones.count() == 1)

assert(Zones.contains(10, 30))
assert(Zones.contains(20, 40))
assert(Zones.contains(15.9, 35.9))
assert(not Zones.contains(9, 35))
assert(not Zones.contains(15, 41))

local secondIndex = Zones.add(100, 200, 110, 210)
assert(secondIndex == 2)
assert(#Zones.findContaining(105, 205) == 1)
assert(Zones.remove(1))
assert(Zones.count() == 1)
assert(not Zones.contains(15, 35))

local inside, shiftedIndex, shiftedZone = Zones.contains(105, 205)
assert(inside)
assert(shiftedIndex == 1)
assert(shiftedZone.minX == 100 and shiftedZone.maxY == 210)
assert(not Zones.remove(2))

print("no-spawn zone tests passed")
