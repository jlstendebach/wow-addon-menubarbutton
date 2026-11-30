-- The button and its drawer. Clicking the button opens the game's menu bar
-- (the micro menu: Character, Spellbook, ... Help) beside it, up to four
-- buttons a row, growing up from the button's bottom edge. It closes when
-- the button is clicked again, a menu button is chosen, anything else is
-- clicked, Escape is pressed, or Edit Mode opens.
--
-- The drawer holds the game's own menu bar, borrowed while it's open, not
-- copies of its buttons: they keep their alert glows, tooltips, keybinds
-- and what they open. The game does the same itself for vehicles and pet
-- battles (MicroMenu:OverrideMicroMenuPosition), and its micro menu code
-- leaves the bar alone while it's parented somewhere else. Closing gives it
-- back to its Edit Mode container, laid out as before. The regular bar is
-- left as it is: hide it yourself if you only want the drawer (hiding its
-- container still lets the drawer show it).

local _, ns = ...
local MenuBarButton = ns.MenuBarButton
local L = MenuBarButton.L

-- Buttons a row, and the space between the drawer and the button (room for
-- the menu bar's border art, which reaches 8 past its buttons).
local COLUMNS = 4
local GAP = 10
local SIZE = 40
-- A cog: reads as "the game's menus" at a glance, and isn't any of the
-- buttons in the drawer (the game's own menu bar art would look like a
-- second copy of one of them).
local ICON = "Interface\\Icons\\INV_Misc_Gear_01"

local button = CreateFrame("Button", "MenuBarButton", UIParent)
button:SetSize(SIZE, SIZE)
button:SetFrameStrata("MEDIUM")
button:SetClampedToScreen(true)
button:SetMovable(true)
button:RegisterForClicks("LeftButtonUp")
-- Framed like an action button: the icon with its own edge trimmed off,
-- inside the game's square button border.
button:SetNormalTexture(ICON)
button:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
button:SetPushedTexture(ICON)
button:GetPushedTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
button:GetPushedTexture():SetVertexColor(0.7, 0.7, 0.7)
button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
-- The border's art is 64 square around a 36 square button.
local border = button:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
border:SetSize(SIZE * 64 / 36, SIZE * 64 / 36)
border:SetPoint("CENTER")
MenuBarButton.Button = button

-- Holds the menu bar while it's borrowed. A child of the button, so the
-- drawer grows and shrinks with it. Named so Escape can close it
-- (UISpecialFrames).
local drawer = CreateFrame("Frame", "MenuBarButtonDrawer", button)
drawer:SetAllPoints(button)
drawer:SetFrameStrata("HIGH")
drawer:Hide()
tinsert(UISpecialFrames, "MenuBarButtonDrawer")

-- Placement ------------------------------------------------------------------

-- Puts the button where the active Edit Mode layout has it.
function MenuBarButton.ApplyPlacement()
    local x, y, scale = MenuBarButton.GetPlacement()
    button:SetScale(scale)
    button:ClearAllPoints()
    -- Offsets are in the button's own (scaled) units.
    button:SetPoint("CENTER", UIParent, "CENTER", x / scale, y / scale)
end

-- Saves where the button is on screen now (after a drag), at the given size,
-- and anchors it by its center again (dragging leaves it anchored by a
-- corner).
function MenuBarButton.SavePlacement(scale)
    local scaleNow = button:GetScale()
    local centerX, centerY = button:GetCenter()
    local screenX, screenY = UIParent:GetCenter()
    MenuBarButton.SetPlacement(centerX * scaleNow - screenX, centerY * scaleNow - screenY, scale or scaleNow)
    MenuBarButton.ApplyPlacement()
end

-- The drawer -----------------------------------------------------------------

-- The menu bar's layout before it was borrowed (nil while the drawer is
-- closed): restored when it's given back.
local borrowed = nil
-- Menu buttons already hooked to close the drawer when chosen. Kept here
-- rather than marked on the game's buttons.
local hooked = {}

local Drawer = {}
MenuBarButton.Drawer = Drawer

function Drawer.IsOpen()
    return borrowed ~= nil
end

-- The bar can be borrowed only from its usual place: not while the game has
-- it elsewhere (a vehicle's bar, a pet battle) or in Edit Mode.
local function CanBorrow()
    if MicroMenu == nil or MicroMenuContainer == nil or MicroMenu:GetParent() ~= MicroMenuContainer then
        return false
    end
    return not (EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive())
end

local function OnChoose()
    Drawer.Close()
end

-- Every menu button closes the drawer once it's been clicked (after it has
-- done what it does).
local function HookButtons()
    for _, child in ipairs({ MicroMenu:GetChildren() }) do
        if child.layoutIndex and not hooked[child] then
            hooked[child] = true
            child:HookScript("OnClick", OnChoose)
        end
    end
end

local events = CreateFrame("Frame")

function Drawer.Open()
    if borrowed or not CanBorrow() then
        return
    end
    borrowed = {
        isHorizontal = MicroMenu.isHorizontal,
        stride = MicroMenu.stride,
        layoutFramesGoingRight = MicroMenu.layoutFramesGoingRight,
        layoutFramesGoingUp = MicroMenu.layoutFramesGoingUp,
        -- Shown here even if it was hidden itself; hidden again on closing.
        hidden = not MicroMenu:IsShown(),
    }
    HookButtons()
    MicroMenu:SetParent(drawer)
    MicroMenu:Show()
    -- A grid of up to four a row, filled left to right from the bottom row
    -- up, its bottom right corner beside the button's bottom left.
    MicroMenu.isHorizontal = true
    MicroMenu.stride = COLUMNS
    MicroMenu.layoutFramesGoingRight = true
    MicroMenu.layoutFramesGoingUp = true
    MicroMenu:ClearAllPoints()
    MicroMenu:SetPoint("BOTTOMRIGHT", button, "BOTTOMLEFT", -GAP, 0)
    drawer:Show()
    MicroMenu:Layout()
    button:LockHighlight()
    events:RegisterEvent("GLOBAL_MOUSE_DOWN")
end

function Drawer.Close()
    local before = borrowed
    if before == nil then
        return
    end
    borrowed = nil
    events:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    button:UnlockHighlight()
    drawer:Hide()
    -- Unless the game took it back first (a vehicle, a pet battle): then its
    -- own code lays it out again.
    if MicroMenu:GetParent() == drawer then
        MicroMenu:SetParent(MicroMenuContainer)
        MicroMenu.isHorizontal = before.isHorizontal
        MicroMenu.stride = before.stride
        MicroMenu.layoutFramesGoingRight = before.layoutFramesGoingRight
        MicroMenu.layoutFramesGoingUp = before.layoutFramesGoingUp
        -- Lays the bar out again and anchors it back to its container.
        MicroMenuContainer:Layout()
        if before.hidden then
            MicroMenu:Hide()
        end
    end
end

function Drawer.Toggle()
    if borrowed then
        Drawer.Close()
    else
        Drawer.Open()
    end
end

-- Escape (UISpecialFrames), hiding the UI (Alt+Z) and anything else that
-- hides the drawer closes it properly.
drawer:SetScript("OnHide", Drawer.Close)

-- A click anywhere but the button (which toggles it) or the drawer (whose
-- buttons close it once chosen) closes it. GLOBAL_MOUSE_DOWN fires for any
-- click, the game world included.
events:SetScript("OnEvent", function()
    if button:IsMouseOver() or MicroMenu:IsMouseOver() then
        return
    end
    Drawer.Close()
end)

button:SetScript("OnClick", function()
    GameTooltip:Hide()
    Drawer.Toggle()
end)

button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(L.TOOLTIP)
    GameTooltip:AddLine(L.TOOLTIP_HELP, 1, 1, 1)
    GameTooltip:Show()
end)
button:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- When the game takes the bar for a vehicle or pet battle, or puts it back,
-- while the drawer has it: the drawer closes and leaves it to the game.
if MicroMenu then
    hooksecurefunc(MicroMenu, "OverrideMicroMenuPosition", Drawer.Close)
    hooksecurefunc(MicroMenu, "ResetMicroMenuPosition", Drawer.Close)
end

MenuBarButton.ApplyPlacement()
