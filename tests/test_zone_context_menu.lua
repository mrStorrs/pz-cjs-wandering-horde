package.path = "42/media/lua/shared/?.lua;" .. package.path
package.preload["ISUI/ISContextMenu"] = function() return {} end
package.preload["ISUI/ISWorldObjectContextMenu"] = function() return {} end

local savedData = {}
local registered = {}
local messages = {}

ModData = {
    getOrCreate = function(key)
        savedData[key] = savedData[key] or {}
        return savedData[key]
    end,
}

isServer = function() return false end
getSpecificPlayer = function()
    return {
        getZ = function() return 0 end,
        Say = function(_, message) table.insert(messages, message) end,
    }
end
screenToIsoX = function(_, x) return x end
screenToIsoY = function(_, _, y) return y end

HaloTextHelper = {
    addGoodText = function(_, message) table.insert(messages, message) end,
}

local function event(name)
    return {
        Add = function(callback) registered[name] = callback end,
    }
end

Events = {
    OnGameStart = event("OnGameStart"),
    EveryOneMinute = event("EveryOneMinute"),
    OnFillWorldObjectContextMenu = event("OnFillWorldObjectContextMenu"),
}

ISWorldObjectContextMenu = {
    setTest = function() return true end,
}

local function newMenu(x, y)
    local menu = { x = x, y = y, options = {} }

    function menu:addOption(label, target, callback, ...)
        local option = { label = label, target = target, callback = callback, args = { ... } }
        table.insert(self.options, option)
        return option
    end

    function menu:addSubMenu(_, submenu)
        self.submenu = submenu
    end

    return menu
end

ISContextMenu = {
    getNew = function() return newMenu(0, 0) end,
}

local function findOption(menu, prefix)
    for _, option in ipairs(menu.options) do
        if option.label:sub(1, #prefix) == prefix then return option end
    end
    return nil
end

local function select(option)
    assert(option and option.callback, "missing selectable context-menu option")
    option.callback(option.target, unpack(option.args))
end

dofile("42/media/lua/client/CJS_WanderingHorde.lua")

local fillMenu = registered.OnFillWorldObjectContextMenu
assert(fillMenu)
assert(fillMenu(0, newMenu(0, 0), {}, true) == true)

local firstContext = newMenu(10, 20)
fillMenu(0, firstContext, {}, false)
assert(firstContext.submenu)
select(findOption(firstContext.submenu, "Start Zone Here"))

local secondContext = newMenu(15, 25)
fillMenu(0, secondContext, {}, false)
select(findOption(secondContext.submenu, "Finish Zone Here"))

local Zones = CJSWanderingHorde.NoSpawnZones
assert(Zones.count() == 1)
assert(Zones.contains(10, 20))
assert(Zones.contains(15, 25))
assert(not Zones.contains(16, 25))

local removeContext = newMenu(12, 22)
fillMenu(0, removeContext, {}, false)
select(findOption(removeContext.submenu, "Remove Zone #1"))
assert(Zones.count() == 0)
assert(#messages == 3)

print("zone context-menu tests passed")
