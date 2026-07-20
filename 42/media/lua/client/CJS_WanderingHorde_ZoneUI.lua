require "ISUI/ISButton"
require "ISUI/ISCollapsableWindowJoypad"
require "ISUI/ISEquippedItem"
require "ISUI/ISModalDialog"
require "ISUI/ISPanelJoypad"
require "ISUI/ISScrollingListBox"
require "ISUI/ISWorldObjectContextMenu"
require "ISUI/Animal/ISAddDesignationAnimalZoneUI"
require "CJS_WanderingHorde_NoSpawnZones"

CJSWanderingHorde = CJSWanderingHorde or {}

local ZoneUI = CJSWanderingHorde.ZoneUI or {}
CJSWanderingHorde.ZoneUI = ZoneUI

if ZoneUI.installed then return end
ZoneUI.installed = true

local NoSpawnZones = CJSWanderingHorde.NoSpawnZones
local FONT_HGT_SMALL = getTextManager():getFontHeight(UIFont.NewSmall)
local FONT_HGT_MEDIUM = getTextManager():getFontHeight(UIFont.NewMedium)
local UI_BORDER_SPACING = 10
local BUTTON_HGT = FONT_HGT_SMALL + 6

local function sidebarTextureWidth()
    local size = getCore():getOptionSidebarSize()
    if size == 6 then size = getCore():getOptionFontSizeReal() - 1 end

    if size == 2 then return 64 end
    if size == 3 then return 80 end
    if size == 4 then return 96 end
    if size == 5 then return 128 end
    return 48
end

local function isVisible(ui)
    if not ui or not ui.getIsVisible then return false end
    return ui:getIsVisible() == true
end

local function mouseInside(x, y, width, height)
    local mouseX = getMouseX()
    local mouseY = getMouseY()
    return mouseX >= x and mouseX < x + width and mouseY >= y and mouseY < y + height
end

CJSWanderingHordeZonePlacement = ISAddDesignationAnimalZoneUI:derive("CJSWanderingHordeZonePlacement")

function CJSWanderingHordeZonePlacement:initialise()
    ISPanelJoypad.initialise(self)

    local buttonWidth = 150
    self.buttonAdd = ISButton:new(
        UI_BORDER_SPACING,
        self:getHeight() - UI_BORDER_SPACING - BUTTON_HGT,
        buttonWidth,
        BUTTON_HGT,
        getText("IGUI_DesignationZone_SetPosition"),
        self,
        ISAddDesignationAnimalZoneUI.onClick
    )
    self.buttonAdd.internal = "ADD"
    self.buttonAdd.anchorTop = false
    self.buttonAdd.anchorBottom = true
    self.buttonAdd:enableAcceptColor()
    self:addChild(self.buttonAdd)
    self.buttonAdd:setVisible(false)

    self.cancel = ISButton:new(
        self:getWidth() - buttonWidth - UI_BORDER_SPACING,
        self:getHeight() - UI_BORDER_SPACING - BUTTON_HGT,
        buttonWidth,
        BUTTON_HGT,
        getText("UI_Cancel"),
        self,
        ISAddDesignationAnimalZoneUI.onClick
    )
    self.cancel.internal = "CANCEL"
    self.cancel.anchorTop = false
    self.cancel.anchorBottom = true
    self.cancel:enableCancelColor()
    self.cancel:initialise()
    self.cancel:instantiate()
    self:addChild(self.cancel)
end

function CJSWanderingHordeZonePlacement:prerender()
    local x = UI_BORDER_SPACING + 1
    local y = UI_BORDER_SPACING + 1

    self:drawRect(
        0,
        0,
        self.width,
        self.height,
        self.backgroundColor.a,
        self.backgroundColor.r,
        self.backgroundColor.g,
        self.backgroundColor.b
    )
    self:drawRectBorder(
        0,
        0,
        self.width,
        self.height,
        self.borderColor.a,
        self.borderColor.r,
        self.borderColor.g,
        self.borderColor.b
    )

    local title = getText("UI_CJSWH_PlacementTitle")
    local titleX = self.width / 2 - getTextManager():MeasureStringX(UIFont.Medium, title) / 2
    self:drawText(title, titleX, y, 1, 1, 1, 1, UIFont.Medium)
    y = y + FONT_HGT_MEDIUM + UI_BORDER_SPACING

    local howTo = getText("UI_CJSWH_PlacementHowTo")
    if getJoypadData(self.playerNum) then
        if self.startingX == nil then
            howTo = getText("IGUI_DesignationZone_HowToJoypadStart")
        else
            howTo = getText("IGUI_DesignationZone_HowToJoypadEnd")
        end
    end
    self:drawText(howTo, x, y + 2, 1, 1, 1, 1, UIFont.Small)
    self:setWidth(math.max(self.width, UI_BORDER_SPACING * 2 + 2 + getTextManager():MeasureStringX(UIFont.Small, howTo)))
    self.cancel:setX(self.width - self.cancel.width - UI_BORDER_SPACING - 1)
    y = y + FONT_HGT_SMALL + UI_BORDER_SPACING

    if not self.startingX or not self.startRenderTile then
        self.widthCorrect = false
        self.heightCorrect = false
        self:highlightSquareAtMousePointer()
        self:highlightSquareAtStartPosition()
        self:updateButtons()
        return
    end

    local startingX = math.min(self.startingX, self.endX)
    local startingY = math.min(self.startingY, self.endY)
    local endX = math.max(self.startingX, self.endX)
    local endY = math.max(self.startingY, self.endY)
    local width = endX - startingX + 1
    local height = endY - startingY + 1

    self.widthCorrect = width >= 1
    self.heightCorrect = height >= 1
    self:drawText(getText("UI_CJSWH_Width", width), x, y + 2, 1, 1, 1, 1, UIFont.NewSmall)
    y = y + FONT_HGT_SMALL
    self:drawText(getText("UI_CJSWH_Height", height), x, y + 2, 1, 1, 1, 1, UIFont.NewSmall)
    y = y + FONT_HGT_SMALL
    self:drawText(getText("UI_CJSWH_Area", width * height), x, y + 2, 1, 1, 1, 1, UIFont.NewSmall)

    local color = self.zoneColor
    addAreaHighlightForPlayer(
        self.playerNum,
        startingX,
        startingY,
        endX + 1,
        endY + 1,
        self.player:getCurrentSquare():getZ(),
        color.r,
        color.g,
        color.b,
        color.a
    )

    self:highlightSquareAtMousePointer()
    self:updateButtons()
end

function CJSWanderingHordeZonePlacement:askCreateZone()
    if not self.drawTileMouse or not self.startingX or not self.startingY or not self.widthCorrect or not self.heightCorrect then
        self:undisplay()
        return
    end

    self.drawTileMouse = false
    self.waitingConfirm = true
    local modal = ISModalDialog:new(
        0,
        0,
        350,
        150,
        getText("UI_CJSWH_CreateConfirm"),
        true,
        self,
        CJSWanderingHordeZonePlacement.onCreateZone,
        self.playerNum
    )
    modal:initialise()
    modal:addToUIManager()
    modal.moveWithMouse = true
    if getJoypadData(self.playerNum) then
        modal:centerOnScreen(self.playerNum)
        modal.prevFocus = self
        setJoypadFocus(self.playerNum, modal)
    end
end

function CJSWanderingHordeZonePlacement:onCreateZone(button)
    if button.internal == "YES" then
        self:addZone()
    else
        self:undisplay()
    end
    self.cancel.enable = true
    self.waitingConfirm = false
end

function CJSWanderingHordeZonePlacement:addZone()
    ISWorldObjectContextMenu.disableWorldMenu = false
    if not self.widthCorrect or not self.heightCorrect then return end

    NoSpawnZones.add(self.startingX, self.startingY, self.endX, self.endY)
    self:setVisible(false)
    self:removeFromUIManager()
    self:reset()
    self.parentUI:populateList(NoSpawnZones.count())
    self.parentUI:setVisible(true)

    if getJoypadData(self.playerNum) then setJoypadFocus(self.playerNum, self.parentUI) end
end

function CJSWanderingHordeZonePlacement:new(x, y, width, height, player)
    height = UI_BORDER_SPACING * 5 + FONT_HGT_MEDIUM + FONT_HGT_SMALL * 4 + BUTTON_HGT + 2
    local o = ISPanelJoypad.new(self, x, y, width, height)
    o.borderColor = { r = 0.4, g = 0.4, b = 0.4, a = 1 }
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0.8 }
    o.zoneColor = { r = 0.85, g = 0.2, b = 0.1, a = 0.5 }
    o.player = player
    o.playerNum = player:getPlayerNum()
    o.drawTileMouse = true
    o.startRenderTile = false
    o.startingX = nil
    o.startingY = nil
    o.endX = nil
    o.endY = nil
    o.widthCorrect = false
    o.heightCorrect = false
    o.buttonBorderColor = { r = 0.7, g = 0.7, b = 0.7, a = 0.5 }
    return o
end

CJSWanderingHordeZonePanel = ISCollapsableWindowJoypad:derive("CJSWanderingHordeZonePanel")

function CJSWanderingHordeZonePanel:initialise()
    ISCollapsableWindowJoypad.initialise(self)

    self.zoneList = ISScrollingListBox:new(
        UI_BORDER_SPACING + 1,
        self:titleBarHeight() + UI_BORDER_SPACING,
        self.width - (UI_BORDER_SPACING + 1) * 2,
        BUTTON_HGT * 13
    )
    self.zoneList:initialise()
    self.zoneList:instantiate()
    self.zoneList.itemheight = BUTTON_HGT
    self.zoneList.selected = 0
    self.zoneList.font = UIFont.NewSmall
    self.zoneList.doDrawItem = self.drawZone
    self.zoneList.drawBorder = true
    self:addChild(self.zoneList)

    local buttonWidth = 150
    local buttonY = self.zoneList:getBottom() + UI_BORDER_SPACING
    self.addZone = ISButton:new(
        self.zoneList.x,
        buttonY,
        buttonWidth,
        BUTTON_HGT,
        getText("UI_CJSWH_AddZone"),
        self,
        CJSWanderingHordeZonePanel.onClick
    )
    self.addZone.internal = "ADDZONE"
    self.addZone:initialise()
    self.addZone:instantiate()
    self.addZone:enableAcceptColor()
    self:addChild(self.addZone)

    self.removeZone = ISButton:new(
        self.width - buttonWidth - UI_BORDER_SPACING - 1,
        buttonY,
        buttonWidth,
        BUTTON_HGT,
        getText("UI_CJSWH_RemoveZone"),
        self,
        CJSWanderingHordeZonePanel.onClick
    )
    self.removeZone.internal = "REMOVEZONE"
    self.removeZone:initialise()
    self.removeZone:instantiate()
    self.removeZone:enableCancelColor()
    self.removeZone.enable = false
    self:addChild(self.removeZone)

    local closeY = buttonY + BUTTON_HGT + FONT_HGT_SMALL * 2 + UI_BORDER_SPACING * 3
    self.closeButton = ISButton:new(
        self.width - buttonWidth - UI_BORDER_SPACING - 1,
        closeY,
        buttonWidth,
        BUTTON_HGT,
        getText("IGUI_CraftUI_Close"),
        self,
        CJSWanderingHordeZonePanel.onClick
    )
    self.closeButton.internal = "CLOSE"
    self.closeButton:initialise()
    self.closeButton:instantiate()
    self.closeButton:enableCancelColor()
    self:addChild(self.closeButton)

    self:setHeight(self.closeButton:getBottom() + UI_BORDER_SPACING + 1)
    self:populateList()
end

function CJSWanderingHordeZonePanel:drawZone(y, item, alt)
    local alpha = 0.9
    self:drawRectBorder(0, y, self:getWidth(), self.itemheight - 1, alpha, self.borderColor.r, self.borderColor.g, self.borderColor.b)
    if self.selected == item.index then self:drawRect(0, y, self:getWidth(), self.itemheight - 1, 0.3, 0.85, 0.2, 0.1) end
    self:drawText(item.item.title, 10, y + 2, 1, 1, 1, alpha, self.font)
    return y + self.itemheight
end

function CJSWanderingHordeZonePanel:populateList(selectIndex)
    self.zoneList:clear()
    for index = 1, NoSpawnZones.count() do
        local zone = NoSpawnZones.get(index)
        if zone then
            local item = {
                index = index,
                zone = zone,
                title = getText("UI_CJSWH_ZoneRow", index, NoSpawnZones.format(zone)),
            }
            self.zoneList:addItem(item.title, item)
        end
    end

    if #self.zoneList.items == 0 then
        self.zoneList.selected = 0
    elseif selectIndex then
        self.zoneList.selected = math.min(math.max(selectIndex, 1), #self.zoneList.items)
    elseif self.zoneList.selected > #self.zoneList.items then
        self.zoneList.selected = #self.zoneList.items
    end
end

function CJSWanderingHordeZonePanel:selectedItem()
    if self.zoneList.selected <= 0 then return nil end
    local row = self.zoneList.items[self.zoneList.selected]
    return row and row.item or nil
end

function CJSWanderingHordeZonePanel:render()
    ISCollapsableWindowJoypad.render(self)

    local selected = self:selectedItem()
    self.removeZone.enable = selected ~= nil
    if #self.zoneList.items == 0 then
        self:drawText(
            getText("UI_CJSWH_EmptyZones"),
            self.zoneList.x + UI_BORDER_SPACING,
            self.zoneList.y + UI_BORDER_SPACING,
            0.7,
            0.7,
            0.7,
            1,
            UIFont.NewSmall
        )
    end
    if selected then
        local zone = selected.zone
        addAreaHighlightForPlayer(
            self.playerNum,
            zone.minX,
            zone.minY,
            zone.maxX + 1,
            zone.maxY + 1,
            math.floor(self.player:getZ()),
            0.85,
            0.2,
            0.1,
            0.5
        )
    end

    local infoY = self.addZone:getBottom() + UI_BORDER_SPACING
    self:drawText(getText("UI_CJSWH_InfoSpawn"), self.addZone.x, infoY, 1, 1, 1, 1, UIFont.NewSmall)
    self:drawText(getText("UI_CJSWH_InfoPathing"), self.addZone.x, infoY + FONT_HGT_SMALL, 1, 1, 1, 1, UIFont.NewSmall)
end

function CJSWanderingHordeZonePanel:close()
    self:setVisible(false)
    self:removeFromUIManager()
    if isJoypadFocusOnElementOrDescendant(self.playerNum, self) then setJoypadFocus(self.playerNum, nil) end
end

function CJSWanderingHordeZonePanel:onClick(button)
    if button.internal == "CLOSE" then
        self:close()
        return
    end

    if button.internal == "ADDZONE" then
        local placement = CJSWanderingHordeZonePlacement:new(
            getPlayerScreenLeft(self.playerNum) + 10,
            getPlayerScreenTop(self.playerNum) + 10,
            420,
            FONT_HGT_MEDIUM * 8,
            self.player
        )
        placement:initialise()
        placement:addToUIManager()
        placement.parentUI = self
        self:setVisible(false)
        if getJoypadData(self.playerNum) then setJoypadFocus(self.playerNum, placement) end
        return
    end

    if button.internal == "REMOVEZONE" then
        local selected = self:selectedItem()
        if not selected then return end

        local modal = ISModalDialog:new(
            0,
            0,
            350,
            150,
            getText("UI_CJSWH_RemoveConfirm", selected.index),
            true,
            self,
            CJSWanderingHordeZonePanel.onRemoveConfirmed,
            self.playerNum,
            selected.index
        )
        modal:initialise()
        modal:addToUIManager()
        modal.moveWithMouse = true
        if getJoypadData(self.playerNum) then
            modal:centerOnScreen(self.playerNum)
            modal.prevFocus = self
            setJoypadFocus(self.playerNum, modal)
        end
    end
end

function CJSWanderingHordeZonePanel:onRemoveConfirmed(button, index)
    if button.internal ~= "YES" then return end
    if NoSpawnZones.remove(index) then self:populateList(index) end
end

function CJSWanderingHordeZonePanel:new(x, y, width, height, player)
    local o = ISCollapsableWindowJoypad.new(self, x, y, width, height)
    o.borderColor = { r = 0.4, g = 0.4, b = 0.4, a = 1 }
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0.8 }
    o.player = player
    o.playerNum = player:getPlayerNum()
    o.moveWithMouse = true
    o:setResizable(false)
    o:setTitle(getText("UI_CJSWH_ZonesTitle"))
    return o
end

ZoneUI.instances = ZoneUI.instances or {}

function ZoneUI.isOpen(playerNum)
    return isVisible(ZoneUI.instances[playerNum])
end

function ZoneUI.toggle(player)
    if not player then return end

    local playerNum = player:getPlayerNum()
    local panel = ZoneUI.instances[playerNum]
    if panel then
        if panel:getIsVisible() then
            panel:close()
        else
            panel:populateList()
            panel:centerOnScreen(playerNum)
            panel:setVisible(true)
            panel:addToUIManager()
            if getJoypadData(playerNum) then setJoypadFocus(playerNum, panel) end
        end
        return
    end

    panel = CJSWanderingHordeZonePanel:new(0, 0, 600, 450, player)
    panel:initialise()
    panel:centerOnScreen(playerNum)
    panel:addToUIManager()
    ZoneUI.instances[playerNum] = panel
    if getJoypadData(playerNum) then setJoypadFocus(playerNum, panel) end
end

local function onSidebarButton(player)
    ZoneUI.toggle(player)
end

local originalInitialise = ISEquippedItem.initialise
local originalPrerender = ISEquippedItem.prerender
local originalRemoveFromUIManager = ISEquippedItem.removeFromUIManager

function ISEquippedItem:initialise(...)
    originalInitialise(self, ...)
    if not self.chr or self.chr:getPlayerNum() ~= 0 or not self.zoneBtn or self.cjsHordeZoneBtn then return end

    local width = sidebarTextureWidth()
    local height = math.floor(width * 0.75)
    local x = self:getAbsoluteX() + self.zoneBtn:getX() + width
    local y = self:getAbsoluteY() + self.zoneBtn:getY()
    self.cjsHordeZoneBtn = ISButton:new(x, y, width, height, "", self.chr, onSidebarButton)
    self.cjsHordeZoneBtn:initialise()
    self.cjsHordeZoneBtn:instantiate()
    self.cjsHordeZoneBtn:setImage(getTexture("media/ui/Skull2.png"))
    self.cjsHordeZoneBtn:forceImageSize(math.floor(width * 0.6), math.floor(height * 0.8))
    self.cjsHordeZoneBtn:setTooltip(getText("UI_CJSWH_ZonesButtonTooltip"))
    self.cjsHordeZoneBtn.background = false
    self.cjsHordeZoneBtn:addToUIManager()
    self.cjsHordeZoneBtn:setVisible(false)
end

function ISEquippedItem:prerender(...)
    originalPrerender(self, ...)
    if not self.cjsHordeZoneBtn or not self.zoneBtn then return end

    local width = sidebarTextureWidth()
    local height = math.floor(width * 0.75)
    local zoneX = self:getAbsoluteX() + self.zoneBtn:getX()
    local zoneY = self:getAbsoluteY() + self.zoneBtn:getY()
    local offset = width
    if self.tmTrapPopup and type(self.tmTrapPopup.panelW) == "number" then offset = self.tmTrapPopup.panelW end

    self.cjsHordeZoneBtn:setX(zoneX + offset)
    self.cjsHordeZoneBtn:setY(zoneY)
    self.cjsHordeZoneBtn:setWidth(width)
    self.cjsHordeZoneBtn:setHeight(height)
    self.cjsHordeZoneBtn:forceImageSize(math.floor(width * 0.6), math.floor(height * 0.8))

    local relatedHover = mouseInside(zoneX, zoneY, width, height)
        or self.cjsHordeZoneBtn:isMouseOver()
        or isVisible(self.tmTrapPopup)
    local panelOpen = ZoneUI.isOpen(self.chr:getPlayerNum())
    local show = relatedHover or panelOpen
    if getCore():getGameMode() == "Tutorial" then show = false end
    self.cjsHordeZoneBtn:setVisible(show)
end

function ISEquippedItem:removeFromUIManager(...)
    if self.cjsHordeZoneBtn then
        self.cjsHordeZoneBtn:removeFromUIManager()
        self.cjsHordeZoneBtn = nil
    end
    originalRemoveFromUIManager(self, ...)
end
