-- The button and its drawer. Clicking the button opens the game's menu bar
-- (the micro menu: Character, Spellbook, ... Help) beside it, up to four
-- buttons a row, growing up from the button's bottom edge. It closes when
-- the button is clicked again, a menu button is chosen, anything else is
-- clicked, Escape is pressed, or Edit Mode opens.
--
-- The drawer holds the game's own menu bar, not copies of its buttons: they
-- keep their alert glows, tooltips, keybinds and what they open. It takes
-- the bar at login and keeps it, and hides the bar's usual place (its Edit
-- Mode container), so there's one menu bar: the drawer's. The game moves
-- the bar itself for vehicles and pet battles
-- (MicroMenu:OverrideMicroMenuPosition) and its micro menu code leaves the
-- bar alone while it's parented somewhere else; when the game gives it back
-- (ResetMicroMenuPosition), the drawer takes it again. Nothing is saved:
-- with the addon off, the bar is where it always was.

local _, ns = ...
local MenuBarButton = ns.MenuBarButton
local L = MenuBarButton.L
local Placement = MenuBarButton.Placement

local Button = {}
MenuBarButton.Button = Button

-- Buttons a row, and the space between the drawer and the button (room for
-- the menu bar's border art, which reaches 8 past its buttons).
local COLUMNS = 4
local GAP = 10
local SIZE = 40

local button = CreateFrame("Button", "MenuBarButtonFrame", UIParent)
button:SetSize(SIZE, SIZE)
button:SetFrameStrata("MEDIUM")
button:SetClampedToScreen(true)
button:SetMovable(true)
button:RegisterForClicks("LeftButtonUp")

-- The picture: your character's portrait, as on the menu bar's Character
-- button, inside the game's square action button border. Centered, with a
-- little trimmed off each edge. The game draws portraits round, so the
-- corners show the dark slot behind it.
local portrait = button:CreateTexture(nil, "ARTWORK")
portrait:SetAllPoints(button)
portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
local slot = button:CreateTexture(nil, "BACKGROUND")
slot:SetAllPoints(button)
slot:SetColorTexture(0, 0, 0, 0.75)

-- Drawn again when the character's look changes (gear, shapeshift) and
-- once the world is loaded (it can be blank before).
local portraitEvents = CreateFrame("Frame")
portraitEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
portraitEvents:RegisterEvent("PORTRAITS_UPDATED")
portraitEvents:RegisterUnitEvent("UNIT_PORTRAIT_UPDATE", "player")
portraitEvents:SetScript("OnEvent", function()
    SetPortraitTexture(portrait, "player")
end)
SetPortraitTexture(portrait, "player")

-- Pressed: the portrait dims, as an action button's icon does.
button:SetScript("OnMouseDown", function()
    portrait:SetVertexColor(0.7, 0.7, 0.7)
end)
button:SetScript("OnMouseUp", function()
    portrait:SetVertexColor(1, 1, 1)
end)
button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
-- The border's art is 64 square around a 36 square button.
local border = button:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
border:SetSize(SIZE * 64 / 36, SIZE * 64 / 36)
border:SetPoint("CENTER")

-- The button's frame, for Edit Mode to put its selection box on.
function Button.Frame()
    return button
end

-- Holds the menu bar, shown while open. A child of the button, so it moves
-- with it, but scaled back to the button's parent's size (ApplyPlacement):
-- sizing the button leaves the menu its usual size. Named so Escape can
-- close it (UISpecialFrames).
local drawer = CreateFrame("Frame", "MenuBarButtonDrawerFrame", button)
drawer:SetAllPoints(button)
drawer:SetFrameStrata("HIGH")
drawer:Hide()
tinsert(UISpecialFrames, "MenuBarButtonDrawerFrame")

-- Placement ------------------------------------------------------------------

-- Puts the button where the active Edit Mode layout has it.
function Button.ApplyPlacement()
    local x, y, scale = Placement.Get()
    button:SetScale(scale)
    drawer:SetScale(1 / scale)
    button:ClearAllPoints()
    -- Offsets are in the button's own (scaled) units.
    button:SetPoint("CENTER", UIParent, "CENTER", x / scale, y / scale)
end

-- Saves where the button is on screen now (after a drag), at the given size,
-- and anchors it by its center again (dragging leaves it anchored by a
-- corner).
function Button.SavePlacement(scale)
    local scaleNow = button:GetScale()
    local centerX, centerY = button:GetCenter()
    local screenX, screenY = UIParent:GetCenter()
    Placement.Set(centerX * scaleNow - screenX, centerY * scaleNow - screenY, scale or scaleNow)
    Button.ApplyPlacement()
end

-- The drawer -----------------------------------------------------------------

-- Menu buttons already hooked to close the drawer when chosen. Kept here
-- rather than marked on the game's buttons.
local hooked = {}

function Button.IsOpen()
    return drawer:IsShown()
end

local function Holding()
    return MicroMenu ~= nil and MicroMenu:GetParent() == drawer
end

local function OnChoose()
    Button.Close()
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

-- Lays the bar out as the drawer: a grid of up to four a row, filled left to
-- right from the bottom row up, its bottom right corner beside the button's
-- bottom left. Done on every open: Edit Mode sets the bar's orientation
-- again whenever it loads its menu bar settings.
local function LayOut()
    MicroMenu.isHorizontal = true
    MicroMenu.stride = COLUMNS
    MicroMenu.layoutFramesGoingRight = true
    MicroMenu.layoutFramesGoingUp = true
    MicroMenu:ClearAllPoints()
    MicroMenu:SetPoint("BOTTOMRIGHT", button, "BOTTOMLEFT", -GAP, 0)
    MicroMenu:Layout()
end

-- Takes the bar from its usual place, unless the game has it elsewhere (a
-- vehicle's bar, a pet battle): it's taken when the game gives it back.
function Button.Take()
    if MicroMenu == nil or MicroMenuContainer == nil or MicroMenu:GetParent() ~= MicroMenuContainer then
        return
    end
    drawer:Hide()
    MicroMenu:SetParent(drawer)
    MicroMenu:Show()
    MicroMenuContainer:Hide()
    HookButtons()
    LayOut()
end

local events = CreateFrame("Frame")

function Button.Open()
    if drawer:IsShown() or not Holding() then
        return
    end
    if EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive() then
        return
    end
    drawer:Show()
    LayOut()
    button:LockHighlight()
    events:RegisterEvent("GLOBAL_MOUSE_DOWN")
end

function Button.Close()
    events:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    button:UnlockHighlight()
    drawer:Hide()
end

function Button.Toggle()
    if drawer:IsShown() then
        Button.Close()
    else
        Button.Open()
    end
end

-- Escape (UISpecialFrames), hiding the UI (Alt+Z) and anything else that
-- hides the drawer closes it properly.
drawer:SetScript("OnHide", Button.Close)

-- A click anywhere but the button (which toggles it) or the drawer (whose
-- buttons close it once chosen) closes it. GLOBAL_MOUSE_DOWN fires for any
-- click, the game world included.
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        Button.Take()
        return
    end
    if button:IsMouseOver() or MicroMenu:IsMouseOver() then
        return
    end
    Button.Close()
end)
events:RegisterEvent("PLAYER_LOGIN")

button:SetScript("OnClick", function()
    GameTooltip:Hide()
    Button.Toggle()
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

-- A vehicle or pet battle takes the bar: the drawer closes. When the game
-- gives it back to its usual place, the drawer takes it again.
if MicroMenu then
    hooksecurefunc(MicroMenu, "OverrideMicroMenuPosition", Button.Close)
    hooksecurefunc(MicroMenu, "ResetMicroMenuPosition", Button.Take)
end

Button.ApplyPlacement()
