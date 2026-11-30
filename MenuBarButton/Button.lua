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

-- Buttons a row, and the space between the drawer and the button (room for
-- the menu bar's border art, which reaches 8 past its buttons).
local COLUMNS = 4
local GAP = 10
local SIZE = 40
-- The picture: the menu bar in miniature, four of its own buttons in a 2 by
-- 2 grid, so it reads as "the menu bar, folded up" and matches the drawer's
-- art. Picked for clear shapes: Quest Log (!), Spellbook, Collections
-- (horseshoe) and the Game Menu (?).
local MINIATURES = { "Questlog", "SpellbookAbilities", "Collections", "GameMenu" }
-- The space inside the border, and between the little buttons.
local INSET = 2
local SPACING = 1
-- If the game ever lacks that art: a cog.
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_Gear_01"

local button = CreateFrame("Button", "MenuBarButton", UIParent)
button:SetSize(SIZE, SIZE)
button:SetFrameStrata("MEDIUM")
button:SetClampedToScreen(true)
button:SetMovable(true)
button:RegisterForClicks("LeftButtonUp")

-- Each little button keeps its art's shape, centered in its quarter.
local miniatures = {}
local cell = (SIZE - 2 * INSET - SPACING) / 2
for i, name in ipairs(MINIATURES) do
    local atlas = "UI-HUD-MicroMenu-" .. name .. "-Up"
    local info = C_Texture.GetAtlasInfo(atlas)
    if info and info.width > 0 and info.height > 0 then
        local fit = math.min(cell / info.width, cell / info.height)
        local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local texture = button:CreateTexture(nil, "ARTWORK")
        texture:SetAtlas(atlas)
        texture:SetSize(info.width * fit, info.height * fit)
        texture:SetPoint("CENTER", button, "TOPLEFT",
            INSET + column * (cell + SPACING) + cell / 2, -(INSET + row * (cell + SPACING) + cell / 2))
        miniatures[#miniatures + 1] = texture
    end
end

-- Framed like an action button: a dark slot inside the game's square button
-- border.
local slot = button:CreateTexture(nil, "BACKGROUND")
slot:SetAllPoints(button)
if #miniatures == #MINIATURES then
    slot:SetColorTexture(0, 0, 0, 0.75)
    -- Pressed: the little buttons dim, as an action button's icon does.
    button:SetScript("OnMouseDown", function()
        for _, texture in ipairs(miniatures) do
            texture:SetVertexColor(0.7, 0.7, 0.7)
        end
    end)
    button:SetScript("OnMouseUp", function()
        for _, texture in ipairs(miniatures) do
            texture:SetVertexColor(1, 1, 1)
        end
    end)
else
    for _, texture in ipairs(miniatures) do
        texture:Hide()
    end
    miniatures = {}
    slot:SetTexture(FALLBACK_ICON)
    slot:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetPushedTexture(FALLBACK_ICON)
    button:GetPushedTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:GetPushedTexture():SetVertexColor(0.7, 0.7, 0.7)
end
button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
-- The border's art is 64 square around a 36 square button.
local border = button:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
border:SetSize(SIZE * 64 / 36, SIZE * 64 / 36)
border:SetPoint("CENTER")
MenuBarButton.Button = button

-- Holds the menu bar, shown while open. A child of the button, so it moves
-- with it, but scaled back to the button's parent's size (ApplyPlacement):
-- sizing the button leaves the menu its usual size. Named so Escape can
-- close it (UISpecialFrames).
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
    drawer:SetScale(1 / scale)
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

-- Menu buttons already hooked to close the drawer when chosen. Kept here
-- rather than marked on the game's buttons.
local hooked = {}

local Drawer = {}
MenuBarButton.Drawer = Drawer

function Drawer.IsOpen()
    return drawer:IsShown()
end

local function Holding()
    return MicroMenu ~= nil and MicroMenu:GetParent() == drawer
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
function Drawer.Take()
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

function Drawer.Open()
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

function Drawer.Close()
    events:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    button:UnlockHighlight()
    drawer:Hide()
end

function Drawer.Toggle()
    if drawer:IsShown() then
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
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        Drawer.Take()
        return
    end
    if button:IsMouseOver() or MicroMenu:IsMouseOver() then
        return
    end
    Drawer.Close()
end)
events:RegisterEvent("PLAYER_LOGIN")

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

-- A vehicle or pet battle takes the bar: the drawer closes. When the game
-- gives it back to its usual place, the drawer takes it again.
if MicroMenu then
    hooksecurefunc(MicroMenu, "OverrideMicroMenuPosition", Drawer.Close)
    hooksecurefunc(MicroMenu, "ResetMicroMenuPosition", Drawer.Take)
end

MenuBarButton.ApplyPlacement()
