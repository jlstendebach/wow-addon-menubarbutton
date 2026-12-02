-- Edit Mode for the button: while Edit Mode is open it gets the game's own
-- blue selection box; click it to select it (yellow) and open its settings
-- (size, reset position), drag it to move it. Each Edit Mode layout keeps
-- its own place and size (Core.lua), applied when the layout changes.
--
-- The game doesn't let addons add their frames to Edit Mode itself, so this
-- is built beside it from the game's own pieces: its selection template,
-- its dialog border and slider. Nothing from another addon or library.
-- Edit Mode's own snapping, Save and Revert don't apply to the button:
-- changes are saved as they're made.

local _, ns = ...
local MenuBarButton = ns.MenuBarButton
local L = MenuBarButton.L
local Button = MenuBarButton.Button
local Placement = MenuBarButton.Placement
local button = Button.Frame()

local EditMode = {}
MenuBarButton.EditMode = EditMode

local owner = {}
local selection, dialog, slider
-- While the dialog fills in the slider: its value changing then is ours.
local filling = false

local function InEditMode()
    return EditModeManagerFrame ~= nil and EditModeManagerFrame:IsEditModeActive()
end

-- The dialog sits beside the button, on whichever side has more room, as
-- the game's own Edit Mode dialog does.
local function PlaceDialog()
    local centerX = button:GetCenter() * button:GetEffectiveScale()
    local screenWidth = UIParent:GetWidth() * UIParent:GetEffectiveScale()
    dialog:ClearAllPoints()
    if centerX < screenWidth / 2 then
        dialog:SetPoint("LEFT", button, "RIGHT", 10, 0)
    else
        dialog:SetPoint("RIGHT", button, "LEFT", -10, 0)
    end
end

local function FillDialog()
    local _, _, scale = Placement.Get()
    local steps = (Placement.MAX_SCALE - Placement.MIN_SCALE) / Placement.SCALE_STEP
    local right = MinimalSliderWithSteppersMixin.Label.Right
    filling = true
    slider:Init(scale * 100, Placement.MIN_SCALE * 100, Placement.MAX_SCALE * 100,
        math.floor(steps + 0.5), {
            [right] = CreateMinimalSliderFormatter(right, function(value)
                return FormatPercentage(value / 100, true)
            end),
        })
    filling = false
    PlaceDialog()
end

local function Deselect()
    if selection:IsSelected() then
        if InEditMode() then
            selection:ShowHighlighted()
        end
    end
    dialog:Hide()
end

local function Select()
    if selection:IsSelected() then
        return
    end
    -- One selection at a time: whatever the game had selected lets go.
    -- (The game's own call, made to be safe to call from addons.)
    EditModeManagerFrame:ClearSelectedSystem()
    selection:ShowSelected()
    FillDialog()
    dialog:Show()
end

local function OnSizeChanged(_, value)
    if filling then
        return
    end
    -- The slider can land between steps (104.99...): round to a step.
    local percentStep = Placement.SCALE_STEP * 100
    local percent = math.floor(value / percentStep + 0.5) * percentStep
    Button.SavePlacement(percent / 100)
    PlaceDialog()
end

-- The selection box: the game's template, with our own clicks and drags
-- (its own would hand the button to Edit Mode, which doesn't know it).
selection = CreateFrame("Frame", nil, button, "EditModeSystemSelectionTemplate")
selection:SetAllPoints(button)
-- The template asks its system for the name it shows.
selection.system = {
    GetSystemName = function()
        return L.TITLE
    end,
}
selection:SetScript("OnMouseDown", Select)
selection:SetScript("OnDragStart", function()
    Select()
    button:StartMoving()
end)
selection:SetScript("OnDragStop", function()
    button:StopMovingOrSizing()
    Button.SavePlacement()
    PlaceDialog()
end)
selection:Hide()

-- The settings dialog, like the game's Edit Mode dialog: its translucent
-- border, title, close button and slider.
dialog = CreateFrame("Frame", "MenuBarButtonEditModePanel", UIParent)
dialog:SetSize(340, 130)
dialog:SetFrameStrata("DIALOG")
dialog:SetFrameLevel(200)
dialog:SetClampedToScreen(true)
dialog:EnableMouse(true)
dialog:Hide()

local border = CreateFrame("Frame", nil, dialog, "DialogBorderTranslucentTemplate")
border:SetAllPoints(dialog)

local title = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
title:SetPoint("TOP", 0, -15)
title:SetText(L.TITLE)

local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT")
close:SetScript("OnClick", Deselect)

local sizeLabel = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
sizeLabel:SetSize(100, 32)
sizeLabel:SetJustifyH("LEFT")
sizeLabel:SetPoint("TOPLEFT", 20, -44)
sizeLabel:SetText(L.SIZE)

slider = CreateFrame("Frame", nil, dialog, "MinimalSliderWithSteppersTemplate")
slider:SetSize(200, 32)
slider:SetPoint("LEFT", sizeLabel, "RIGHT", 5, 0)
slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, OnSizeChanged, owner)

local reset = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
reset:SetSize(220, 22)
reset:SetPoint("BOTTOM", 0, 18)
reset:SetText(L.RESET_POSITION)
reset:SetScript("OnClick", function()
    Placement.Reset()
    Button.ApplyPlacement()
    PlaceDialog()
end)

-- Edit Mode opening and closing: when the game shows or hides its own
-- frames' selection boxes. Not the "EditMode.Enter" and "EditMode.Exit"
-- events: the game sends those last, after setting up its other Edit Mode
-- frames, so any error there (another addon moving one of them) and they
-- never come. Showing the boxes is the first thing it does. It also hides
-- and shows them, without those events, while a window is open over Edit
-- Mode.
hooksecurefunc(EditModeManagerFrame, "ShowSystemSelections", function()
    Button.Close()
    selection:ShowHighlighted()
end)

hooksecurefunc(EditModeManagerFrame, "HideSystemSelections", function()
    dialog:Hide()
    selection:Hide()
end)

-- Selecting one of the game's own frames lets go of the button.
hooksecurefunc(EditModeManagerFrame, "SelectSystem", Deselect)

-- A layout was loaded or switched to: put the button where that layout has
-- it.
hooksecurefunc(EditModeManagerFrame, "UpdateLayoutInfo", function()
    Button.ApplyPlacement()
    if dialog:IsShown() then
        FillDialog()
    end
end)

-- The saved place is only loaded by now (and the layout, if the game has
-- told Edit Mode which it is yet).
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", Button.ApplyPlacement)

-- Test-only handles on the frames this file builds.
EditMode._test = {}
function EditMode._test.Selection() return selection end
function EditMode._test.Dialog() return dialog end
function EditMode._test.Slider() return slider end
function EditMode._test.Reset() return reset end
function EditMode._test.Close() return close end
