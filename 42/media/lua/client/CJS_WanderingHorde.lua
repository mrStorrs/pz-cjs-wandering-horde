if isServer() then return end

require "ISUI/ISContextMenu"
require "ISUI/ISWorldObjectContextMenu"
require "CJS_WanderingHorde_NoSpawnZones"

CJSWanderingHorde = CJSWanderingHorde or {}

local TWO_PI = math.pi * 2
local STARTUP_SPAWN_GUARD_HOURS = 0.25
local NoSpawnZones = CJSWanderingHorde.NoSpawnZones

local defaults = {
    Enabled = true,
    SpawnChance = 65,
    MinSpawnHours = 8,
    MaxSpawnHours = 18,
    DaylightOnly = true,
    DaylightStartHour = 6,
    DaylightEndHour = 20,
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
local pendingGuaranteedSpawnHour
local pendingGuaranteedSpawnTimeOfDay
local nextHordeId = 1
local startupLogged = false
local startupSpawnBlockedUntilHour
local startupCleanupPending = false
local currentSessionToken
local pendingZoneCorners = {}

local function option(key)
    local vars = SandboxVars and SandboxVars.CJSWanderingHorde
    if vars and vars[key] ~= nil then return vars[key] end
    return defaults[key]
end

local function debugLog(message)
    if option("Debug") then print("[CJS Wandering Horde] " .. tostring(message)) end
end

local function fmtHour(value)
    return string.format("%.2f", tonumber(value) or 0)
end

local function fmtDistance(value)
    if value == nil then return "nil" end
    return string.format("%.1f", tonumber(value) or 0)
end

local function fmtTimeOfDay(value)
    value = tonumber(value) or 0
    local hour = math.floor(value)
    local minute = math.floor((value - hour) * 60 + 0.5)

    if minute >= 60 then
        hour = hour + 1
        minute = 0
    end

    hour = hour % 24
    return string.format("%02d:%02d", hour, minute)
end

local function fmtPoint(point)
    if not point then return "nil" end
    return string.format(
        "%d,%d,%d",
        math.floor(point.x or 0),
        math.floor(point.y or 0),
        math.floor(point.z or 0)
    )
end

local function showZoneMessage(player, message)
    if HaloTextHelper and HaloTextHelper.addGoodText then
        HaloTextHelper.addGoodText(player, message)
    else
        player:Say(message)
    end
end

local function setFirstZoneCorner(playerIndex, x, y)
    pendingZoneCorners[playerIndex] = { x = x, y = y }
    local player = getSpecificPlayer(playerIndex)
    showZoneMessage(player, "First horde no-spawn corner set at " .. tostring(x) .. "," .. tostring(y))
    debugLog("no-spawn zone first corner set: player=" .. tostring(playerIndex) .. ", point=" .. tostring(x) .. "," .. tostring(y))
end

local function cancelZone(playerIndex)
    pendingZoneCorners[playerIndex] = nil
    local player = getSpecificPlayer(playerIndex)
    showZoneMessage(player, "Horde no-spawn zone selection cancelled")
end

local function finishZone(playerIndex, x, y)
    local first = pendingZoneCorners[playerIndex]
    if not first then return end

    local index, zone = NoSpawnZones.add(first.x, first.y, x, y)
    pendingZoneCorners[playerIndex] = nil

    local player = getSpecificPlayer(playerIndex)
    showZoneMessage(player, "Horde no-spawn zone #" .. tostring(index) .. " created")
    debugLog("no-spawn zone created: index=" .. tostring(index) .. ", bounds=" .. NoSpawnZones.format(zone))
end

local function removeZone(playerIndex, index)
    local zone = NoSpawnZones.get(index)
    if not zone or not NoSpawnZones.remove(index) then return end

    local player = getSpecificPlayer(playerIndex)
    showZoneMessage(player, "Horde no-spawn zone removed")
    debugLog("no-spawn zone removed: index=" .. tostring(index) .. ", bounds=" .. NoSpawnZones.format(zone))
end
local function clickedWorldPoint(playerIndex, context)
    local player = getSpecificPlayer(playerIndex)
    if not player then return nil end

    local z = math.floor(player:getZ())
    return {
        x = math.floor(screenToIsoX(playerIndex, context.x, context.y, z)),
        y = math.floor(screenToIsoY(playerIndex, context.x, context.y, z)),
    }
end

local function onFillWorldObjectContextMenu(playerIndex, context, _, test)
    if test then return ISWorldObjectContextMenu.setTest() end

    local point = clickedWorldPoint(playerIndex, context)
    if not point then return end

    local parent = context:addOption("Wandering Horde No-Spawn Zones")
    local menu = ISContextMenu:getNew(context)
    context:addSubMenu(parent, menu)

    local first = pendingZoneCorners[playerIndex]
    if first then
        menu:addOption(
            "Finish Zone Here (first corner " .. tostring(first.x) .. "," .. tostring(first.y) .. ")",
            playerIndex,
            finishZone,
            point.x,
            point.y
        )
        menu:addOption("Cancel Zone Selection", playerIndex, cancelZone)
    else
        menu:addOption("Start Zone Here", playerIndex, setFirstZoneCorner, point.x, point.y)
    end

    local matches = NoSpawnZones.findContaining(point.x, point.y)
    for _, match in ipairs(matches) do
        menu:addOption(
            "Remove Zone #" .. tostring(match.index) .. " (" .. NoSpawnZones.format(match.zone) .. ")",
            playerIndex,
            removeZone,
            match.index
        )
    end
end

local function optionSummary()
    local keys = {
        "Enabled",
        "SpawnChance",
        "MinSpawnHours",
        "MaxSpawnHours",
        "DaylightOnly",
        "DaylightStartHour",
        "DaylightEndHour",
        "MinSpawnDistance",
        "MaxSpawnDistance",
        "DestinationDistance",
        "CleanupDistance",
        "ArrivalRadius",
        "MaxActiveHordes",
        "BaseHordeSize",
        "HoursPerExtraZombie",
        "SizeVariance",
        "MaxHordeSize",
        "FormationRadius",
        "RepathMinutes",
        "MaxHordeHours",
        "Debug",
    }
    local parts = {}

    for _, key in ipairs(keys) do
        table.insert(parts, key .. "=" .. tostring(option(key)))
    end

    return table.concat(parts, ", ")
end

local function countReason(counts, reason)
    reason = tostring(reason or "unknown")
    counts[reason] = (counts[reason] or 0) + 1
end

local function formatReasonCounts(counts)
    local parts = {}

    for reason, count in pairs(counts) do
        table.insert(parts, reason .. "=" .. tostring(count))
    end

    table.sort(parts)
    if #parts == 0 then return "none" end
    return table.concat(parts, ", ")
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

local function timeOfDay(now)
    local ok, result = pcall(function()
        return getGameTime():getTimeOfDay()
    end)

    if ok and result ~= nil then return result % 24 end

    local hours = now or worldHours()
    return hours - math.floor(hours / 24) * 24
end

local function daylightWindow()
    local startHour = clamp(math.floor(option("DaylightStartHour")), 0, 23)
    local endHour = clamp(math.floor(option("DaylightEndHour")), startHour + 1, 24)
    return startHour, endHour
end

local function isWithinDaylightWindow(now)
    if not option("DaylightOnly") then return true end

    local currentTime = timeOfDay(now)
    local startHour, endHour = daylightWindow()
    return currentTime >= startHour and currentTime < endHour
end

local function randomDaylightSpawnHour(now)
    local startHour, endHour = daylightWindow()
    local currentTime = timeOfDay(now)
    local dayStart = now - currentTime
    local startMinute = startHour * 60
    local endMinute = endHour * 60 - 1
    local selectedMinute = randInt(startMinute, endMinute)
    local selectedTimeOfDay = selectedMinute / 60
    local scheduledHour = dayStart + selectedTimeOfDay

    if currentTime >= startHour then scheduledHour = scheduledHour + 24 end
    if scheduledHour <= now then scheduledHour = scheduledHour + 24 end

    return scheduledHour, selectedTimeOfDay
end

local function setPendingGuaranteedSpawn(hour, selectedTimeOfDay, reason)
    pendingGuaranteedSpawnHour = hour
    pendingGuaranteedSpawnTimeOfDay = selectedTimeOfDay
    debugLog(
        "pending daylight spawn scheduled: reason="
            .. tostring(reason)
            .. ", due="
            .. fmtHour(pendingGuaranteedSpawnHour)
            .. " ("
            .. fmtTimeOfDay(pendingGuaranteedSpawnTimeOfDay)
            .. ")"
    )
end

local function queuePendingGuaranteedSpawn(now, reason)
    if pendingGuaranteedSpawnHour ~= nil then
        debugLog(
            "pending daylight spawn already scheduled: reason="
                .. tostring(reason)
                .. ", existingDue="
                .. fmtHour(pendingGuaranteedSpawnHour)
                .. " ("
                .. fmtTimeOfDay(pendingGuaranteedSpawnTimeOfDay)
                .. ")"
        )
        return
    end

    local scheduledHour, selectedTimeOfDay = randomDaylightSpawnHour(now)
    setPendingGuaranteedSpawn(scheduledHour, selectedTimeOfDay, reason)
end

local function reschedulePendingGuaranteedSpawn(now, reason)
    local currentTime = timeOfDay(now)
    local _, endHour = daylightWindow()
    local retryTimeOfDay = currentTime + (1 / 60)

    if isWithinDaylightWindow(now) and retryTimeOfDay < endHour then
        setPendingGuaranteedSpawn(now + (1 / 60), retryTimeOfDay, reason)
        return
    end

    local scheduledHour, selectedTimeOfDay = randomDaylightSpawnHour(now)
    setPendingGuaranteedSpawn(scheduledHour, selectedTimeOfDay, reason)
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

local function removeZombie(zombie)
    if not zombie then return end
    pcall(function()
        zombie:removeFromWorld()
        zombie:removeFromSquare()
    end)
end

local function playerInsideLegacyRVInterior(player)
    if not player or not RVInterior or type(RVInterior.playerInsideInterior) ~= "function" then return false end

    local ok, result = pcall(RVInterior.playerInsideInterior, player)
    return ok and result ~= nil
end

local function playerInsideProjectRVInterior(player)
    if not player then return false end

    if type(CheckIfInRV) == "function" then
        local ok, inside = pcall(CheckIfInRV, player)
        if ok and inside then return true end
    end

    local ok, inside = pcall(function()
        local modData
        if ModData and type(ModData.getOrCreate) == "function" then
            modData = ModData.getOrCreate("modPROJECTRVInterior")
        end

        local pmd = player:getModData()
        local playerId = pmd and pmd.projectRV_playerId
        if playerId and modData then
            local players = modData and modData.Players
            local playerData = players and players[playerId]
            if playerData and playerData.ActualRoom then return true end
        end

        local hasProjectRVData = modData
            and (modData.Players ~= nil or modData.Vehicles ~= nil or modData.AssignedRooms ~= nil)
        if hasProjectRVData then return player:getX() > 22500 and player:getY() > 12000 end
        return false
    end)

    return ok and inside or false
end

local function currentSpawnBlockReason(player, now)
    if not player then return "no player" end
    if not player:getCurrentSquare() then return "player square unavailable" end
    if startupCleanupPending then return "startup cleanup pending" end
    if startupSpawnBlockedUntilHour and now < startupSpawnBlockedUntilHour then return "startup join guard" end
    if playerInsideLegacyRVInterior(player) then return "inside RV_Interior cell" end
    if playerInsideProjectRVInterior(player) then return "inside PROJECTRVInterior cell" end
    return nil
end

-- Horde zombies persist in saves, but the in-memory horde table does not.
local function cleanupOrphanedStartupHordeZombies(player)
    if not currentSessionToken then return false end
    if not player or not player:getCurrentSquare() then return false end

    local cell = getCell()
    local zombieList = cell and cell:getZombieList()
    if not zombieList then return false end

    local removed = 0
    for i = zombieList:size() - 1, 0, -1 do
        local zombie = zombieList:get(i)
        local modData = zombie and zombie:getModData()
        if modData and modData.cjsWanderingHordeId ~= nil and modData.cjsWanderingHordeSession ~= currentSessionToken then
            removeZombie(zombie)
            removed = removed + 1
        end
    end

    if startupCleanupPending then
        startupCleanupPending = false
        debugLog("startup orphan cleanup completed: removed=" .. tostring(removed))
    elseif removed > 0 then
        debugLog("orphan cleanup removed loaded horde zombies: removed=" .. tostring(removed))
    end

    return true
end

local function isUsableSquare(square, requireHidden, rejectNoSpawnZone)
    if not square then return false, false end
    if not square:isOutside() then return false, false end
    if not square:isSolidFloor() then return false, false end
    if not square:isFree(false) then return false, false end
    if square:isSolid() or square:isSolidTrans() then return false, false end
    if requireHidden and square:IsOnScreen() then return false, false end
    if rejectNoSpawnZone and NoSpawnZones.contains(square:getX(), square:getY()) then return false, true end
    return true, false
end

local function findSquareNear(x, y, z, radius, requireHidden, rejectNoSpawnZone)
    local cell = getCell()
    local baseX = math.floor(x)
    local baseY = math.floor(y)
    local baseZ = math.floor(z)
    local noSpawnZoneRejections = 0

    for _ = 1, 24 do
        local testX = baseX + randInt(-radius, radius)
        local testY = baseY + randInt(-radius, radius)
        local square = cell:getGridSquare(testX, testY, baseZ)
        local usable, blockedByNoSpawnZone = isUsableSquare(square, requireHidden, rejectNoSpawnZone)
        if usable then return square, noSpawnZoneRejections end
        if blockedByNoSpawnZone then
            noSpawnZoneRejections = noSpawnZoneRejections + 1
        elseif baseZ ~= 0 then
            square = cell:getGridSquare(testX, testY, 0)
            usable, blockedByNoSpawnZone = isUsableSquare(square, requireHidden, rejectNoSpawnZone)
            if usable then return square, noSpawnZoneRejections end
            if blockedByNoSpawnZone then noSpawnZoneRejections = noSpawnZoneRejections + 1 end
        end
    end

    return nil, noSpawnZoneRejections
end

local function scheduleNextSpawn(now)
    local minHours = option("MinSpawnHours")
    local maxHours = math.max(minHours, option("MaxSpawnHours"))
    local delay = randInt(minHours, maxHours)
    nextSpawnHour = now + delay
    debugLog(
        "next spawn roll scheduled: now="
            .. fmtHour(now)
            .. ", delayHours="
            .. tostring(delay)
            .. ", due="
            .. fmtHour(nextSpawnHour)
    )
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

local function newRouteStats()
    return {
        attempts = 0,
        noSpawnSquare = 0,
        noSpawnZone = 0,
        tooClose = 0,
        noTargetSquare = 0,
    }
end

local function formatRouteStats(stats)
    if not stats then return "none" end
    return "attempts="
        .. tostring(stats.attempts or 0)
        .. ", noSpawnSquare="
        .. tostring(stats.noSpawnSquare or 0)
        .. ", noSpawnZone="
        .. tostring(stats.noSpawnZone or 0)
        .. ", tooClose="
        .. tostring(stats.tooClose or 0)
        .. ", noTargetSquare="
        .. tostring(stats.noTargetSquare or 0)
end

local function chooseRoute(player)
    local px = player:getX()
    local py = player:getY()
    local pz = math.floor(player:getZ())
    local minSpawnDistance = option("MinSpawnDistance")
    local maxSpawnDistance = math.max(minSpawnDistance, option("MaxSpawnDistance"))
    local stats = newRouteStats()

    for _ = 1, 32 do
        stats.attempts = stats.attempts + 1
        local angle = randFloat(0, TWO_PI)
        local dirX = math.cos(angle)
        local dirY = math.sin(angle)
        local spawnDistance = randInt(minSpawnDistance, maxSpawnDistance)
        local destinationDistance = option("DestinationDistance")
        local spawnX = px + dirX * spawnDistance
        local spawnY = py + dirY * spawnDistance
        local spawnSquare, noSpawnZoneRejections = findSquareNear(spawnX, spawnY, pz, 10, true, true)
        stats.noSpawnZone = stats.noSpawnZone + noSpawnZoneRejections

        if not spawnSquare then
            stats.noSpawnSquare = stats.noSpawnSquare + 1
        else
            local actualDistance = distance2d(spawnSquare:getX(), spawnSquare:getY(), px, py)
            if actualDistance < minSpawnDistance then
                stats.tooClose = stats.tooClose + 1
            else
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
                        spawnDistance = actualDistance,
                        targetDistance = distance2d(targetSquare:getX(), targetSquare:getY(), px, py),
                        attempts = stats.attempts,
                        stats = stats,
                    }, stats
                end

                stats.noTargetSquare = stats.noTargetSquare + 1
            end
        end
    end

    return nil, stats
end

local function issuePath(zombie, target)
    if not isValidZombie(zombie) then return false, "invalid zombie" end
    if zombie:getTarget() then return false, "has target" end
    if zombie:getThumpTarget() then return false, "has thump target" end
    if zombie:getEatBodyTarget() then return false, "has eat-body target" end

    local ok, err = pcall(function()
        zombie:pathToLocation(math.floor(target.x), math.floor(target.y), math.floor(target.z))
        zombie:getModData().cjsWanderingHordeTargetX = target.x
        zombie:getModData().cjsWanderingHordeTargetY = target.y
    end)

    if not ok then return false, "path error: " .. tostring(err) end
    return true, "issued"
end

local function spawnZombieForHorde(horde, route, index)
    local radius = option("FormationRadius")
    local spawnSquare, noSpawnZoneRejections = findSquareNear(
        route.spawn.x,
        route.spawn.y,
        route.spawn.z,
        radius,
        true,
        true
    )
    if not spawnSquare then
        if noSpawnZoneRejections > 0 then return nil, "formation blocked by no-spawn zone", false end
        return nil, "no formation square", false
    end

    local x = spawnSquare:getX() + randFloat(0.1, 0.9)
    local y = spawnSquare:getY() + randFloat(0.1, 0.9)
    local zombie = createZombie(x, y, spawnSquare:getZ(), nil, 0, IsoDirections.S)
    if not zombie then return nil, "createZombie returned nil", false end

    zombie:getModData().cjsWanderingHordeId = horde.id
    zombie:getModData().cjsWanderingHordeIndex = index
    zombie:getModData().cjsWanderingHordeSession = currentSessionToken
    zombie:setTarget(nil)
    local pathIssued, pathReason = issuePath(zombie, route.target)
    return zombie, pathReason, pathIssued
end

local function spawnHorde(player)
    local spawnBlockReason = currentSpawnBlockReason(player, worldHours())
    if spawnBlockReason then
        debugLog("spawn blocked: reason=" .. spawnBlockReason)
        return false
    end

    local route, routeStats = chooseRoute(player)
    if not route then
        debugLog(
            "spawn failed: no valid route from player="
                .. fmtPoint({ x = player:getX(), y = player:getY(), z = player:getZ() })
                .. " ("
                .. formatRouteStats(routeStats)
                .. ")"
        )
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
    local spawnFailures = {}
    local pathFailures = {}
    local initialPathIssued = 0
    debugLog(
        "horde "
            .. tostring(horde.id)
            .. " route chosen: player="
            .. fmtPoint(route.origin)
            .. ", spawn="
            .. fmtPoint(route.spawn)
            .. " (dist="
            .. fmtDistance(route.spawnDistance)
            .. "), target="
            .. fmtPoint(route.target)
            .. " (dist="
            .. fmtDistance(route.targetDistance)
            .. "), "
            .. formatRouteStats(routeStats)
    )

    for i = 1, desiredSize do
        local zombie, reason, pathIssued = spawnZombieForHorde(horde, route, i)
        if zombie then
            table.insert(horde.zombies, zombie)
            if pathIssued then
                initialPathIssued = initialPathIssued + 1
            else
                countReason(pathFailures, reason)
            end
        else
            countReason(spawnFailures, reason)
        end
    end

    debugLog(
        "horde "
            .. tostring(horde.id)
            .. " spawn result: desired="
            .. tostring(desiredSize)
            .. ", created="
            .. tostring(#horde.zombies)
            .. ", initialPathIssued="
            .. tostring(initialPathIssued)
            .. ", spawnFailures={"
            .. formatReasonCounts(spawnFailures)
            .. "}, pathFailures={"
            .. formatReasonCounts(pathFailures)
            .. "}"
    )

    if #horde.zombies == 0 then
        debugLog("horde " .. tostring(horde.id) .. " discarded: no zombies were created")
        return false
    end

    hordes[horde.id] = horde
    debugLog("horde " .. tostring(horde.id) .. " activated with " .. tostring(#horde.zombies) .. " zombies")
    return true
end

local function tryPendingGuaranteedSpawn(player, now)
    if pendingGuaranteedSpawnHour == nil or now < pendingGuaranteedSpawnHour then return end

    if not option("DaylightOnly") then
        debugLog("pending daylight spawn cleared because Daylight Only is disabled")
        pendingGuaranteedSpawnHour = nil
        pendingGuaranteedSpawnTimeOfDay = nil
        return
    end

    if not isWithinDaylightWindow(now) then
        reschedulePendingGuaranteedSpawn(now, "outside daylight window")
        return
    end

    local spawnBlockReason = currentSpawnBlockReason(player, now)
    if spawnBlockReason then
        debugLog("pending daylight spawn blocked: " .. spawnBlockReason)
        reschedulePendingGuaranteedSpawn(now, spawnBlockReason)
        return
    end

    if activeHordeCount() >= option("MaxActiveHordes") then
        debugLog(
            "pending daylight spawn blocked: active horde cap "
                .. tostring(activeHordeCount())
                .. "/"
                .. tostring(option("MaxActiveHordes"))
        )
        reschedulePendingGuaranteedSpawn(now, "active horde cap")
        return
    end

    debugLog(
        "pending daylight spawn due: now="
            .. fmtHour(now)
            .. " ("
            .. fmtTimeOfDay(timeOfDay(now))
            .. "), scheduled="
            .. fmtHour(pendingGuaranteedSpawnHour)
            .. " ("
            .. fmtTimeOfDay(pendingGuaranteedSpawnTimeOfDay)
            .. ")"
    )

    if spawnHorde(player) then
        debugLog("pending daylight spawn completed")
        pendingGuaranteedSpawnHour = nil
        pendingGuaranteedSpawnTimeOfDay = nil
        return
    end

    debugLog("pending daylight spawn attempt failed; retrying during daylight")
    reschedulePendingGuaranteedSpawn(now, "spawn attempt failed")
end

local function compactHordeZombies(horde)
    local kept = {}
    for _, zombie in ipairs(horde.zombies) do
        if isValidZombie(zombie) then table.insert(kept, zombie) end
    end
    if #kept ~= #horde.zombies then
        debugLog(
            "horde "
                .. tostring(horde.id)
                .. " compacted: removed="
                .. tostring(#horde.zombies - #kept)
                .. ", remaining="
                .. tostring(#kept)
        )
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

local function logCleanupHold(horde, reason, detail)
    if horde.lastCleanupHoldReason == reason then return end
    horde.lastCleanupHoldReason = reason
    debugLog("cleanup held for horde " .. tostring(horde.id) .. ": " .. detail)
end

local function shouldCleanupHorde(horde, now)
    local center = hordeCenter(horde)
    if not center then return true, "no valid zombies" end

    local target = horde.route.target
    local targetDistance = distance2d(center.x, center.y, target.x, target.y)
    local oldEnough = now - horde.createdHour >= option("MaxHordeHours")

    if targetDistance <= option("ArrivalRadius") and not horde.arrived then
        horde.arrived = true
        debugLog(
            "horde "
                .. tostring(horde.id)
                .. " arrived near target: center="
                .. fmtPoint({ x = center.x, y = center.y, z = target.z })
                .. ", target="
                .. fmtPoint(target)
                .. ", distance="
                .. fmtDistance(targetDistance)
        )
    end

    if oldEnough and not horde.maxLifetimeLogged then
        horde.maxLifetimeLogged = true
        debugLog(
            "horde "
                .. tostring(horde.id)
                .. " reached max lifetime: ageHours="
                .. fmtHour(now - horde.createdHour)
        )
    end

    if not horde.arrived and not oldEnough then return false, "traveling" end

    local nearest = nearestPlayerDistance(center.x, center.y)
    if nearest ~= nil and nearest < option("CleanupDistance") then
        logCleanupHold(
            horde,
            "near-player",
            "nearestPlayerDistance="
                .. fmtDistance(nearest)
                .. " below CleanupDistance="
                .. tostring(option("CleanupDistance"))
        )
        return false, "near-player"
    end

    local visibleCount = 0
    for _, zombie in ipairs(horde.zombies) do
        if isValidZombie(zombie) and isSeenByAnyPlayer(zombie) then visibleCount = visibleCount + 1 end
    end

    if visibleCount > 0 then
        logCleanupHold(horde, "visible", "visibleZombies=" .. tostring(visibleCount))
        return false, "visible"
    end

    return true, horde.arrived and "arrived-and-clear" or "expired-and-clear"
end

local function pathHordeToTarget(horde, label)
    local issued = 0
    local failures = {}

    for _, zombie in ipairs(horde.zombies) do
        local ok, reason = issuePath(zombie, horde.route.target)
        if ok then
            issued = issued + 1
        else
            countReason(failures, reason)
        end
    end

    debugLog(
        label
            .. " horde "
            .. tostring(horde.id)
            .. ": issued="
            .. tostring(issued)
            .. "/"
            .. tostring(#horde.zombies)
            .. ", target="
            .. fmtPoint(horde.route.target)
            .. ", failures={"
            .. formatReasonCounts(failures)
            .. "}"
    )

    return issued
end

local function updateHorde(horde, now)
    compactHordeZombies(horde)
    if #horde.zombies == 0 then
        debugLog("horde " .. tostring(horde.id) .. " removed: no valid zombies remain")
        return false
    end

    local cleanup, cleanupReason = shouldCleanupHorde(horde, now)
    if cleanup then
        for _, zombie in ipairs(horde.zombies) do removeZombie(zombie) end
        debugLog(
            "cleaned up horde "
                .. tostring(horde.id)
                .. ": reason="
                .. tostring(cleanupReason)
                .. ", zombiesRemoved="
                .. tostring(#horde.zombies)
        )
        return false
    end

    local repathHours = option("RepathMinutes") / 60
    if not horde.arrived and now - horde.lastPathHour >= repathHours then
        pathHordeToTarget(horde, "repath")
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
    cleanupOrphanedStartupHordeZombies(player)

    if nextSpawnHour == nil then
        local scheduleBase = now
        if startupSpawnBlockedUntilHour and startupSpawnBlockedUntilHour > scheduleBase then
            scheduleBase = startupSpawnBlockedUntilHour
        end
        scheduleNextSpawn(scheduleBase)
    end

    updateHordes(now)
    tryPendingGuaranteedSpawn(player, now)

    if now < nextSpawnHour then return end
    local spawnBlockReason = currentSpawnBlockReason(player, now)
    if spawnBlockReason then
        nextSpawnHour = now + (1 / 60)
        debugLog(
            "spawn timer blocked: reason="
                .. spawnBlockReason
                .. ", retry="
                .. fmtHour(nextSpawnHour)
                .. " ("
                .. fmtTimeOfDay(timeOfDay(nextSpawnHour))
                .. ")"
        )
        return
    end

    debugLog(
        "spawn timer due: now="
            .. fmtHour(now)
            .. " ("
            .. fmtTimeOfDay(timeOfDay(now))
            .. ")"
            .. ", due="
            .. fmtHour(nextSpawnHour)
            .. ", activeHordes="
            .. tostring(activeHordeCount())
            .. "/"
            .. tostring(option("MaxActiveHordes"))
    )
    scheduleNextSpawn(now)

    if activeHordeCount() >= option("MaxActiveHordes") then
        debugLog(
            "spawn skipped: active horde cap "
                .. tostring(activeHordeCount())
                .. "/"
                .. tostring(option("MaxActiveHordes"))
        )
        return
    end

    local roll = ZombRand(100)
    debugLog("spawn chance roll: roll=" .. tostring(roll) .. ", chance=" .. tostring(option("SpawnChance")))
    if roll >= option("SpawnChance") then
        debugLog("spawn skipped: chance roll missed")
        return
    end

    if option("DaylightOnly") and not isWithinDaylightWindow(now) then
        queuePendingGuaranteedSpawn(now, "successful roll outside daylight window")
        return
    end

    if not spawnHorde(player) then debugLog("spawn attempt finished without activating a horde") end
end

local function onGameStart()
    local now = worldHours()
    if not startupLogged then
        startupLogged = true
        debugLog("loaded with options: " .. optionSummary())
    end

    currentSessionToken = tostring(math.floor(now * 60)) .. "-" .. tostring(ZombRand(1000000))
    startupSpawnBlockedUntilHour = now + STARTUP_SPAWN_GUARD_HOURS
    startupCleanupPending = true
    cleanupOrphanedStartupHordeZombies(getPlayer())
    debugLog(
        "startup spawn guard active until="
            .. fmtHour(startupSpawnBlockedUntilHour)
            .. " ("
            .. fmtTimeOfDay(timeOfDay(startupSpawnBlockedUntilHour))
            .. ")"
    )
    scheduleNextSpawn(startupSpawnBlockedUntilHour)
end

Events.OnGameStart.Add(onGameStart)
Events.EveryOneMinute.Add(onMinute)
Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)
