local function derive(base)
    local child = {}
    child.__index = child
    setmetatable(child, { __index = base })
    function child:derive()
        return derive(self)
    end
    return child
end

local function panelClass()
    local class = derive({})
    function class.new(self, x, y, width, height)
        return setmetatable({ x = x, y = y, width = width, height = height }, self)
    end
    function class.initialise() end
    function class.render() end
    return class
end

ISPanelJoypad = panelClass()
ISCollapsableWindowJoypad = panelClass()
ISScrollingListBox = panelClass()
ISModalDialog = panelClass()
ISAddDesignationAnimalZoneUI = panelClass()

ISButton = panelClass()
function ISButton:new(x, y, width, height, title, target, onclick)
    local button = setmetatable({
        x = x,
        y = y,
        width = width,
        height = height,
        title = title,
        target = target,
        onclick = onclick,
        visible = true,
        mouseOver = false,
    }, self)

    function button:instantiate() end
    function button:addToUIManager() self.added = true end
    function button:removeFromUIManager() self.removed = true end
    function button:setVisible(value)
        assert(type(value) == "boolean", "button visibility must be a boolean")
        self.visible = value
    end
    function button:getIsVisible() return self.visible end
    function button:isMouseOver() return self.mouseOver end
    function button:setImage(value) self.image = value end
    function button:forceImageSize(widthValue, heightValue)
        self.imageWidth = widthValue
        self.imageHeight = heightValue
    end
    function button:setTooltip(value) self.tooltip = value end
    function button:setX(value) self.x = value end
    function button:setY(value) self.y = value end
    function button:setWidth(value) self.width = value end
    function button:setHeight(value) self.height = value end
    return button
end

local originalInitialiseCalls = 0
local originalPrerenderCalls = 0
local originalRemoveCalls = 0
ISEquippedItem = {
    initialise = function() originalInitialiseCalls = originalInitialiseCalls + 1 end,
    prerender = function() originalPrerenderCalls = originalPrerenderCalls + 1 end,
    removeFromUIManager = function() originalRemoveCalls = originalRemoveCalls + 1 end,
}
ISEquippedItem.__index = ISEquippedItem

local requiredGlobals = {
    ["ISUI/ISButton"] = ISButton,
    ["ISUI/ISCollapsableWindowJoypad"] = ISCollapsableWindowJoypad,
    ["ISUI/ISEquippedItem"] = ISEquippedItem,
    ["ISUI/ISModalDialog"] = ISModalDialog,
    ["ISUI/ISPanelJoypad"] = ISPanelJoypad,
    ["ISUI/ISScrollingListBox"] = ISScrollingListBox,
    ["ISUI/ISWorldObjectContextMenu"] = {},
    ["ISUI/Animal/ISAddDesignationAnimalZoneUI"] = ISAddDesignationAnimalZoneUI,
}
for name, value in pairs(requiredGlobals) do
    local captured = value
    package.preload[name] = function() return captured end
end

local addedZone
local removedZone
local fakeZones = {
    add = function(x1, y1, x2, y2)
        addedZone = { x1, y1, x2, y2 }
        return 1
    end,
    remove = function(index)
        removedZone = index
        return true
    end,
    count = function() return addedZone and 1 or 0 end,
    get = function() return nil end,
    format = function() return "" end,
}
package.preload["CJS_WanderingHorde_NoSpawnZones"] = function()
    CJSWanderingHorde = CJSWanderingHorde or {}
    CJSWanderingHorde.NoSpawnZones = fakeZones
    return fakeZones
end

UIFont = { Small = 1, NewSmall = 2, Medium = 3, NewMedium = 4 }
getTextManager = function()
    return {
        getFontHeight = function(_, font) return font == UIFont.NewMedium and 20 or 12 end,
        MeasureStringX = function(_, _, value) return #tostring(value) * 7 end,
    }
end
getText = function(key, ...)
    local result = key
    for index, value in ipairs({ ... }) do result = result:gsub("%%" .. tostring(index), tostring(value)) end
    return result
end

local gameMode = "Sandbox"
getCore = function()
    return {
        getOptionSidebarSize = function() return 1 end,
        getOptionFontSizeReal = function() return 2 end,
        getGameMode = function() return gameMode end,
    }
end

local mouseX = 0
local mouseY = 0
getMouseX = function() return mouseX end
getMouseY = function() return mouseY end
getTexture = function(path) return path end
getJoypadData = function() return nil end
ISWorldObjectContextMenu = { disableWorldMenu = false }

dofile("42/media/lua/client/CJS_WanderingHorde_ZoneUI.lua")

assert(CJSWanderingHorde.ZoneUI and CJSWanderingHorde.ZoneUI.toggle)

local player = { getPlayerNum = function() return 0 end }
local equipped = setmetatable({
    chr = player,
    zoneBtn = {
        getX = function() return 20 end,
        getY = function() return 30 end,
    },
    getAbsoluteX = function() return 10 end,
    getAbsoluteY = function() return 15 end,
}, ISEquippedItem)

equipped:initialise()
assert(originalInitialiseCalls == 1)
assert(equipped.cjsHordeZoneBtn)
assert(equipped.cjsHordeZoneBtn.added)
assert(not equipped.cjsHordeZoneBtn:getIsVisible())
assert(equipped.cjsHordeZoneBtn.image == "media/ui/Skull2.png")

equipped.tmTrapPopup = {
    panelW = 151,
    getIsVisible = function() return true end,
}
equipped:prerender()
assert(originalPrerenderCalls == 1)
assert(equipped.cjsHordeZoneBtn.x == 181)
assert(equipped.cjsHordeZoneBtn.y == 45)
assert(equipped.cjsHordeZoneBtn:getIsVisible())

equipped.tmTrapPopup = nil
mouseX = 0
mouseY = 0
equipped:prerender()
assert(not equipped.cjsHordeZoneBtn:getIsVisible())

mouseX = 31
mouseY = 46
equipped:prerender()
assert(equipped.cjsHordeZoneBtn.x == 78)
assert(equipped.cjsHordeZoneBtn:getIsVisible())

gameMode = "Tutorial"
equipped:prerender()
assert(not equipped.cjsHordeZoneBtn:getIsVisible())

local parentVisible
local selectedIndex
local placement = setmetatable({
    widthCorrect = true,
    heightCorrect = true,
    startingX = 100,
    startingY = 200,
    endX = 125,
    endY = 240,
    playerNum = 0,
    setVisible = function() end,
    removeFromUIManager = function() end,
    reset = function() ISWorldObjectContextMenu.disableWorldMenu = false end,
    parentUI = {
        populateList = function(_, index) selectedIndex = index end,
        setVisible = function(_, value) parentVisible = value end,
    },
}, { __index = CJSWanderingHordeZonePlacement })

ISWorldObjectContextMenu.disableWorldMenu = true
placement:addZone()
assert(addedZone[1] == 100 and addedZone[2] == 200)
assert(addedZone[3] == 125 and addedZone[4] == 240)
assert(selectedIndex == 1 and parentVisible)
assert(not ISWorldObjectContextMenu.disableWorldMenu)

local repopulatedAfterRemoval
local zonePanel = setmetatable({
    populateList = function(_, index) repopulatedAfterRemoval = index end,
}, { __index = CJSWanderingHordeZonePanel })
zonePanel:onRemoveConfirmed({ internal = "YES" }, 1)
assert(removedZone == 1)
assert(repopulatedAfterRemoval == 1)

equipped:removeFromUIManager()
assert(originalRemoveCalls == 1)
assert(equipped.cjsHordeZoneBtn == nil)

print("zone sidebar tests passed")
