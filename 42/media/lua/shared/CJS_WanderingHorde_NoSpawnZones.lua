CJSWanderingHorde = CJSWanderingHorde or {}

local Zones = CJSWanderingHorde.NoSpawnZones or {}
CJSWanderingHorde.NoSpawnZones = Zones

Zones.DATA_KEY = "cjsWanderingHordeNoSpawnZones"
Zones.DATA_VERSION = 1

local FIELDS = { "MinX", "MaxX", "MinY", "MaxY" }

local function zoneKey(index, field)
    return "zone" .. tostring(index) .. field
end

local function getData()
    local data = ModData.getOrCreate(Zones.DATA_KEY)
    local count = math.floor(tonumber(data.zoneCount) or 0)
    if count < 0 then count = 0 end

    data.version = Zones.DATA_VERSION
    data.zoneCount = count
    return data
end

local function readZone(data, index)
    local minX = tonumber(data[zoneKey(index, "MinX")])
    local maxX = tonumber(data[zoneKey(index, "MaxX")])
    local minY = tonumber(data[zoneKey(index, "MinY")])
    local maxY = tonumber(data[zoneKey(index, "MaxY")])
    if not minX or not maxX or not minY or not maxY then return nil end

    return {
        minX = math.floor(minX),
        maxX = math.floor(maxX),
        minY = math.floor(minY),
        maxY = math.floor(maxY),
    }
end

local function writeZone(data, index, zone)
    data[zoneKey(index, "MinX")] = zone.minX
    data[zoneKey(index, "MaxX")] = zone.maxX
    data[zoneKey(index, "MinY")] = zone.minY
    data[zoneKey(index, "MaxY")] = zone.maxY
end

local function clearZone(data, index)
    for _, field in ipairs(FIELDS) do
        data[zoneKey(index, field)] = nil
    end
end

function Zones.count()
    return getData().zoneCount
end

function Zones.get(index)
    index = math.floor(tonumber(index) or 0)
    local data = getData()
    if index < 1 or index > data.zoneCount then return nil end
    return readZone(data, index)
end

function Zones.add(x1, y1, x2, y2)
    x1 = math.floor(tonumber(x1))
    y1 = math.floor(tonumber(y1))
    x2 = math.floor(tonumber(x2))
    y2 = math.floor(tonumber(y2))

    local zone = {
        minX = math.min(x1, x2),
        maxX = math.max(x1, x2),
        minY = math.min(y1, y2),
        maxY = math.max(y1, y2),
    }
    local data = getData()
    local index = data.zoneCount + 1
    writeZone(data, index, zone)
    data.zoneCount = index
    return index, zone
end

function Zones.remove(index)
    index = math.floor(tonumber(index) or 0)
    local data = getData()
    local count = data.zoneCount
    if index < 1 or index > count then return false end

    for current = index, count - 1 do
        for _, field in ipairs(FIELDS) do
            data[zoneKey(current, field)] = data[zoneKey(current + 1, field)]
        end
    end

    clearZone(data, count)
    data.zoneCount = count - 1
    return true
end

function Zones.contains(x, y)
    x = math.floor(tonumber(x))
    y = math.floor(tonumber(y))

    local data = getData()
    for index = 1, data.zoneCount do
        local zone = readZone(data, index)
        if zone and x >= zone.minX and x <= zone.maxX and y >= zone.minY and y <= zone.maxY then
            return true, index, zone
        end
    end

    return false
end

function Zones.findContaining(x, y)
    x = math.floor(tonumber(x))
    y = math.floor(tonumber(y))

    local matches = {}
    local data = getData()
    for index = 1, data.zoneCount do
        local zone = readZone(data, index)
        if zone and x >= zone.minX and x <= zone.maxX and y >= zone.minY and y <= zone.maxY then
            table.insert(matches, { index = index, zone = zone })
        end
    end
    return matches
end

function Zones.format(zone)
    if not zone then return "unknown" end
    return string.format("%d,%d to %d,%d", zone.minX, zone.minY, zone.maxX, zone.maxY)
end

return Zones
