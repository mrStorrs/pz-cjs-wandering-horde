if isServer() then return end

CJSWanderingHorde = CJSWanderingHorde or {}

local TWO_PI = math.pi * 2

local defaults = {
    Enabled = true,
    SpawnChance = 65,
    MinSpawnHours = 8,
    MaxSpawnHours = 18,
    MinSpawnDistance = 75,
    MaxSpawnDistance = 100,
    DestinationDistance = 95,
    CleanupDistance = 80,
    ArrivalRadius = 18,
    MaxActiveHordes = 1,
    BaseHordeSize = 10,
    HoursPerExtraZombie = 24,
    SizeVariance = 5,
    MaxHordeSize = 45,
    FormationRadius = 8,
    RepathMinutes = 4,
    MaxHordeHours = 10,
    Debug = false,
}

local hordes = {}
local nextSpawnHour
local nextHordeId = 1

local function option(key)
    local vars = SandboxVars and SandboxVars.CJSWanderingHorde
    if vars and vars[key] ~= nil then return vars[key] end
    return defaults[key]
end

local function debugLog(message)
    if option("Debug") then print("[CJS Wandering Horde] " .. tostring(message)) end
end

local function worldHours()
    return getGameTime():getWorldAgeHours()
end

local function clamp(value, minValue, maxValue)
    if value < minValue then return minValue end
    if value > maxValue then return maxValue end
    return value
end

local function randInt(minValue, maxValue)
    minValue = math.floor(minValue)
    maxValue = math.floor(maxValue)
    if maxValue <= minValue then return minValue end
    return minValue + ZombRand(maxValue - minValue + 1)
end

local function randFloat(minValue, maxValue)
    if ZombRandFloat then return ZombRandFloat(minValue, maxValue) end
    return minValue + (ZombRand(10000) / 10000) * (maxValue - minValue)
end

local function distance2d(ax, ay, bx, by)
    local dx = ax - bx
    local dy = ay - by
    return math.sqrt(dx * dx + dy * dy)
end

local function getPlayers()
    local result = {}
    local players = IsoPlayer:getPlayers()
    if players then
        for i = 0, players:size() - 1 do
            local player = players:get(i)
            if player and not player:isDead() then table.insert(result, player) end
        end
    end
    return result
end

local function nearestPlayerDistance(x, y)
    local nearest
    local players = getPlayers()
    for _, player in ipairs(players) do
        local dist = distance2d(x, y, player:getX(), player:getY())
        if nearest == nil or dist < nearest then nearest = dist end
    end
    return nearest
end

local function isSeenByAnyPlayer(zombie)
    local square = zombie and zombie:getSquare()
    if not square then return false end

    local players = getPlayers()
    for _, player in ipairs(players) do
        local playerNum = player:getPlayerNum()
        if player:CanSee(zombie) and square:isCanSee(playerNum) then return true end
    end

    return false
end

local function isValidZombie(zombie)
    if zombie == nil or zombie:isDead() then return false end

    local ok, exists = pcall(function()
        return zombie:isExistInTheWorld()
    end)

    return not ok or exists
end

local function isUsableSquare(square, requireHidden)
    if not square then return false end
    if not square:isOutside() then return false end
    if not square:isSolidFloor() then return false end
    if not square:isFree(false) then return false end
    if square:isSolid() or square:isSolidTrans() then return false end
    if requireHidden and square:IsOnScreen() then return false end
    return true
end

local function findSquareNear(x, y, z, radius, requireHidden)
    local cell = getCell()
    local baseX = math.floor(x)
    local baseY = math.floor(y)
    local baseZ = math.floor(z)

    for _ = 1, 24 do
        local testX = baseX + randInt(-radius, radius)
        local testY = baseY + randInt(-radius, radius)
        local square = cell:getGridSquare(testX, testY, baseZ)
        if isUsableSquare(square, requireHidden) then return square end

        if baseZ ~= 0 then
            square = cell:getGridSquare(testX, testY, 0)
            if isUsableSquare(square, requireHidden) then return square end
        end
    end

    return nil
end

local function scheduleNextSpawn(now)
    local minHours = option("MinSpawnHours")
    local maxHours = math.max(minHours, option("MaxSpawnHours"))
    nextSpawnHour = now + randInt(minHours, maxHours)
    debugLog("next spawn roll at world hour " .. tostring(nextSpawnHour))
end

local function activeHordeCount()
    local count = 0
    for _, horde in pairs(hordes) do
        if horde ~= nil then count = count + 1 end
    end
    return count
end

local function hordeSizeForPlayer(player)
    local survivedHours = player:getHoursSurvived() or worldHours()
    local scaled = option("BaseHordeSize") + math.floor(survivedHours / math.max(1, option("HoursPerExtraZombie")))
    scaled = scaled + randInt(0, option("SizeVariance"))
    return clamp(scaled, 1, option("MaxHordeSize"))
end

local function chooseRoute(player)
    local px = player:getX()
    local py = player:getY()
    local pz = math.floor(player:getZ())
    local minSpawnDistance = option("MinSpawnDistance")
    local maxSpawnDistance = math.max(minSpawnDistance, option("MaxSpawnDistance"))

    for _ = 1, 32 do
        local angle = randFloat(0, TWO_PI)
        local dirX = math.cos(angle)
        local dirY = math.sin(angle)
        local spawnDistance = randInt(minSpawnDistance, maxSpawnDistance)
        local destinationDistance = option("DestinationDistance")
        local spawnX = px + dirX * spawnDistance
        local spawnY = py + dirY * spawnDistance
        local spawnSquare = findSquareNear(spawnX, spawnY, pz, 10, true)

        if spawnSquare then
            local actualDistance = distance2d(spawnSquare:getX(), spawnSquare:getY(), px, py)
            if actualDistance >= minSpawnDistance then
                local targetSquare = findSquareNear(
                    px - dirX * destinationDistance,
                    py - dirY * destinationDistance,
                    pz,
                    14,
                    false
                )

                if targetSquare then
                    return {
                        origin = { x = px, y = py, z = pz },
                        spawn = { x = spawnSquare:getX(), y = spawnSquare:getY(), z = spawnSquare:getZ() },
                        target = {
                            x = targetSquare:getX(),
                            y = targetSquare:getY(),
                            z = targetSquare:getZ(),
                        },
                    }
                end
            end
        end
    end

    return nil
end

local function issuePath(zombie, target)
    if not isValidZombie(zombie) then return false end
    if zombie:getTarget() or zombie:getThumpTarget() or zombie:getEatBodyTarget() then return false end

    zombie:pathToLocation(math.floor(target.x), math.floor(target.y), math.floor(target.z))
    zombie:getModData().cjsWanderingHordeTargetX = target.x
    zombie:getModData().cjsWanderingHordeTargetY = target.y
    return true
end

local function spawnZombieForHorde(horde, route, index)
    local radius = option("FormationRadius")
    local spawnSquare = findSquareNear(route.spawn.x, route.spawn.y, route.spawn.z, radius, true)
    if not spawnSquare then return nil end

    local x = spawnSquare:getX() + randFloat(0.1, 0.9)
    local y = spawnSquare:getY() + randFloat(0.1, 0.9)
    local zombie = createZombie(x, y, spawnSquare:getZ(), nil, 0, IsoDirections.S)
    if not zombie then return nil end

    zombie:getModData().cjsWanderingHordeId = horde.id
    zombie:getModData().cjsWanderingHordeIndex = index
    zombie:setTarget(nil)
    issuePath(zombie, route.target)
    return zombie
end

local function spawnHorde(player)
    local route = chooseRoute(player)
    if not route then
        debugLog("no valid hidden outside spawn square found")
        return false
    end

    local horde = {
        id = nextHordeId,
        zombies = {},
        route = route,
        createdHour = worldHours(),
        lastPathHour = worldHours(),
        arrived = false,
    }
    nextHordeId = nextHordeId + 1

    local desiredSize = hordeSizeForPlayer(player)
    for i = 1, desiredSize do
        local zombie = spawnZombieForHorde(horde, route, i)
        if zombie then table.insert(horde.zombies, zombie) end
    end

    if #horde.zombies == 0 then
        debugLog("horde spawn failed after finding route")
        return false
    end

    hordes[horde.id] = horde
    debugLog("spawned horde " .. horde.id .. " with " .. #horde.zombies .. " zombies")
    return true
end

local function removeZombie(zombie)
    if not zombie then return end
    pcall(function()
        zombie:removeFromWorld()
        zombie:removeFromSquare()
    end)
end

local function compactHordeZombies(horde)
    local kept = {}
    for _, zombie in ipairs(horde.zombies) do
        if isValidZombie(zombie) then table.insert(kept, zombie) end
    end
    horde.zombies = kept
end

local function hordeCenter(horde)
    local x = 0
    local y = 0
    local count = 0

    for _, zombie in ipairs(horde.zombies) do
        if isValidZombie(zombie) then
            x = x + zombie:getX()
            y = y + zombie:getY()
            count = count + 1
        end
    end

    if count == 0 then return nil end
    return { x = x / count, y = y / count }
end

local function shouldCleanupHorde(horde, now)
    local center = hordeCenter(horde)
    if not center then return true end

    local target = horde.route.target
    local targetDistance = distance2d(center.x, center.y, target.x, target.y)
    local oldEnough = now - horde.createdHour >= option("MaxHordeHours")

    if targetDistance <= option("ArrivalRadius") then horde.arrived = true end
    if not horde.arrived and not oldEnough then return false end

    local nearest = nearestPlayerDistance(center.x, center.y)
    if nearest ~= nil and nearest < option("CleanupDistance") then return false end

    for _, zombie in ipairs(horde.zombies) do
        if isValidZombie(zombie) and isSeenByAnyPlayer(zombie) then return false end
    end

    return true
end

local function updateHorde(horde, now)
    compactHordeZombies(horde)
    if #horde.zombies == 0 then return false end

    if shouldCleanupHorde(horde, now) then
        for _, zombie in ipairs(horde.zombies) do removeZombie(zombie) end
        debugLog("cleaned up horde " .. horde.id)
        return false
    end

    local repathHours = option("RepathMinutes") / 60
    if not horde.arrived and now - horde.lastPathHour >= repathHours then
        for _, zombie in ipairs(horde.zombies) do issuePath(zombie, horde.route.target) end
        horde.lastPathHour = now
    end

    return true
end

local function updateHordes(now)
    for id, horde in pairs(hordes) do
        if not updateHorde(horde, now) then hordes[id] = nil end
    end
end

local function onMinute()
    if not option("Enabled") then return end

    local player = getPlayer()
    if not player or player:isDead() then return end

    local now = worldHours()
    if nextSpawnHour == nil then scheduleNextSpawn(now) end

    updateHordes(now)

    if now < nextSpawnHour then return end
    scheduleNextSpawn(now)

    if activeHordeCount() >= option("MaxActiveHordes") then
        debugLog("spawn skipped: active horde cap")
        return
    end

    if ZombRand(100) >= option("SpawnChance") then
        debugLog("spawn roll missed")
        return
    end

    spawnHorde(player)
end

local function onGameStart()
    scheduleNextSpawn(worldHours())
end

Events.OnGameStart.Add(onGameStart)
Events.EveryOneMinute.Add(onMinute)
