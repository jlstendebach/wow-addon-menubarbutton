-- A minimal WoW: Forever client: just enough to load the addon and drive it
-- from tests/test.py, the game's micro menu and Edit Mode the way its own
-- code does (Blizzard_MicroMenu and Blizzard_EditMode, build 1.60.1 (71139):
-- docs/architecture.md, "The game's code we rely on"). Not the real client:
-- anything here still needs checking in game. Grow it as the addon uses more
-- of the game, keeping each piece as small as the tests need, and say in a
-- comment what it stands in for and any game quirk it copies.
local stub = {}
_G.__stub = stub

-- Errors reported to the game's error handler (a broken script, a hook).
stub.errors = {}
function geterrorhandler()
    return function(message) table.insert(stub.errors, message) end
end

stub.metadata = {}
stub.mouseOver = nil      -- the frame the mouse is over (IsMouseOver)
stub.clearSelected = 0    -- times EditModeManagerFrame:ClearSelectedSystem ran
local eventFrames = {}

-- Frames ------------------------------------------------------------------
local Frame = {}
Frame.__index = Frame

local function Texture()
    local t = { __shown = true }
    for _, m in ipairs({ "SetTexCoord", "SetPoint", "SetAllPoints" }) do
        t[m] = function() end
    end
    function t:SetTexture(file) self.__file = file end
    function t:SetColorTexture(r, g, b, a) self.__color = { r, g, b, a } end
    function t:SetAtlas(atlas) self.__atlas = atlas end
    function t:SetSize(w, h) self.__w, self.__h = w, h end
    function t:SetVertexColor(r) self.__dim = r end
    function t:Hide() self.__shown = false end
    return t
end

local function FontString()
    local fs = { __text = nil }
    function fs:SetText(t) self.__text = t end
    function fs:GetText() return self.__text end
    function fs:SetPoint() end
    function fs:SetSize() end
    function fs:SetJustifyH() end
    return fs
end

function CreateFrame(kind, name, parent, template)
    local f = setmetatable({
        __kind = kind, __shown = true, __parent = parent, __scripts = {}, __hooks = {},
        __events = {}, __scale = 1, __points = {}, __children = {}, __template = template,
    }, Frame)
    if parent then table.insert(parent.__children, f) end
    if name then _G[name] = f end
    eventFrames[#eventFrames + 1] = f
    if template and stub.templates[template] then stub.templates[template](f) end
    return f
end

function Frame:SetSize(w, h) self.__w, self.__h = w, h end
function Frame:SetWidth(w) self.__w = w end
function Frame:SetHeight(h) self.__h = h end
function Frame:GetWidth() return self.__w or 0 end
function Frame:GetHeight() return self.__h or 0 end
function Frame:SetFrameStrata(s) self.__strata = s end
function Frame:SetFrameLevel(l) self.__level = l end
function Frame:SetClampedToScreen() end
function Frame:SetMovable(m) self.__movable = m end
function Frame:EnableMouse() end
function Frame:RegisterForClicks() end
function Frame:SetNormalTexture(t) self.__normal = t; self.__normalTexture = Texture() end
function Frame:GetNormalTexture() return self.__normalTexture end
function Frame:SetPushedTexture() self.__pushed = Texture() end
function Frame:GetPushedTexture() return self.__pushed end
function Frame:SetHighlightTexture() end
function Frame:LockHighlight() self.__locked = true end
function Frame:UnlockHighlight() self.__locked = false end
function Frame:SetText(t) self.__text = t end
function Frame:GetText() return self.__text end
function Frame:CreateFontString() return FontString() end
function Frame:CreateTexture()
    local texture = Texture()
    self.__textures = self.__textures or {}
    table.insert(self.__textures, texture)
    return texture
end

function Frame:SetScale(s) self.__scale = s end
function Frame:GetScale() return self.__scale end
function Frame:GetEffectiveScale()
    local s, f = 1, self
    while f do s = s * f.__scale; f = f.__parent end
    return s
end

function Frame:ClearAllPoints() self.__points = {}; self.__movedTo = nil end
function Frame:SetPoint(point, relativeTo, relativePoint, x, y)
    -- SetPoint("TOP", 0, -15) style: offsets without a frame.
    if type(relativeTo) == "number" then
        relativeTo, relativePoint, x, y = self.__parent, point, relativeTo, relativePoint
    end
    self.__movedTo = nil
    table.insert(self.__points, { point, relativeTo or self.__parent, relativePoint or point, x or 0, y or 0 })
end
function Frame:SetAllPoints(other) self.__points = { { "ALL", other or self.__parent } } end
function Frame:GetPoint(i)
    local p = self.__points[i or 1]
    if p then return p[1], p[2], p[3], p[4], p[5] end
end
function Frame:GetNumPoints() return #self.__points end

-- Centers, in the frame's own units. Only what the addon uses: anchored by
-- its center to UIParent's center, or wherever a drag left it.
function Frame:GetCenter()
    if self == UIParent then return self.__w / 2, self.__h / 2 end
    local s = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if self.__movedTo then return self.__movedTo[1] / s, self.__movedTo[2] / s end
    local p = self.__points[1]
    assert(p and p[1] == "CENTER" and p[2] == UIParent, "GetCenter: stub only knows CENTER on UIParent")
    return UIParent.__w / 2 / s + p[4], UIParent.__h / 2 / s + p[5]
end
function Frame:StartMoving() self.__moving = true end
function Frame:StopMovingOrSizing() self.__moving = false end

function Frame:SetParent(p)
    if self.__parent then
        for i, c in ipairs(self.__parent.__children) do
            if c == self then table.remove(self.__parent.__children, i) break end
        end
    end
    self.__parent = p
    if p then table.insert(p.__children, self) end
end
function Frame:GetParent() return self.__parent end
function Frame:GetChildren() return unpack(self.__children) end

function Frame:IsShown() return self.__shown end
function Frame:IsVisible()
    local f = self
    while f do
        if not f.__shown then return false end
        f = f.__parent
    end
    return true
end
-- OnShow and OnHide run for the frame and every shown frame inside it, as
-- they come and go from the screen (hiding UIParent hides them all).
local function Each(f, event)
    f:__Run(event)
    for _, c in ipairs(f.__children) do
        if c.__shown then Each(c, event) end
    end
end
function Frame:Show()
    if self.__shown then return end
    self.__shown = true
    if self:IsVisible() then Each(self, "OnShow") end
end
function Frame:Hide()
    if not self.__shown then return end
    local was = self:IsVisible()
    self.__shown = false
    if was then Each(self, "OnHide") end
end
function Frame:SetShown(s) if s then self:Show() else self:Hide() end end

function Frame:SetScript(event, fn) self.__scripts[event] = fn; self.__hooks[event] = nil end
function Frame:GetScript(event) return self.__scripts[event] end
function Frame:HookScript(event, fn)
    self.__hooks[event] = self.__hooks[event] or {}
    table.insert(self.__hooks[event], fn)
end
function Frame:__Run(event, ...)
    if self.__scripts[event] then self.__scripts[event](self, ...) end
    for _, fn in ipairs(self.__hooks[event] or {}) do fn(self, ...) end
end

function Frame:IsMouseOver()
    local f = stub.mouseOver
    while f do
        if f == self then return true end
        f = f.__parent
    end
    return false
end

function Frame:RegisterEvent(e) self.__events[e] = true end
function Frame:RegisterUnitEvent(e, unit) self.__events[e] = true; self.__unit = unit end
function Frame:UnregisterEvent(e) self.__events[e] = nil end
function Frame:IsEventRegistered(e) return self.__events[e] == true end

function stub.Fire(event, ...)
    for _, f in ipairs(eventFrames) do
        if f.__events[event] then f:__Run("OnEvent", event, ...) end
    end
end

function stub.Listening(event)
    for _, f in ipairs(eventFrames) do
        if f.__events[event] then return true end
    end
    return false
end

-- A click: the button's OnClick, then its hooks.
function stub.Click(f, mouse)
    f:__Run("OnClick", mouse or "LeftButton")
end

-- A mouse press anywhere: over a frame (or the world, with nil), as the
-- game sends GLOBAL_MOUSE_DOWN before the click.
function stub.MouseDown(over)
    stub.mouseOver = over
    stub.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
end

-- Dragging a frame so its center lands at x, y (UIParent's units).
function stub.DragTo(f, x, y)
    f.__points = {}
    f.__movedTo = { x, y }
end

-- Templates ---------------------------------------------------------------
stub.templates = {}

-- EditModeSystemSelectionTemplate (Blizzard_EditMode): only what the addon
-- leans on. Its own scripts would hand the frame to Edit Mode.
stub.templates.EditModeSystemSelectionTemplate = function(f)
    f.parent = f.__parent
    f.isSelected = false
    function f:ShowHighlighted() self.isSelected = false; self.__look = "highlight"; self:Show() end
    function f:ShowSelected() self.isSelected = true; self.__look = "selected"; self:Show() end
    function f:IsSelected() return self.isSelected end
    f:SetScript("OnMouseDown", function() EditModeManagerFrame:SelectSystem(f.parent) end)
end

-- MinimalSliderWithSteppersTemplate: a callback registry with a value.
stub.templates.MinimalSliderWithSteppersTemplate = function(f)
    f.__callbacks = {}
    function f:RegisterCallback(event, fn, owner)
        self.__callbacks[event] = self.__callbacks[event] or {}
        table.insert(self.__callbacks[event], { fn, owner })
    end
    function f:Init(value, minValue, maxValue, steps, formatters)
        self.min, self.max, self.steps, self.formatters = minValue, maxValue, steps, formatters
        self:SetValue(value)
    end
    function f:SetValue(value)
        self.value = math.max(self.min, math.min(value, self.max))
        for _, cb in ipairs(self.__callbacks[MinimalSliderWithSteppersMixin.Event.OnValueChanged] or {}) do
            cb[1](cb[2], self.value)
        end
    end
end

-- The game's micro menu ---------------------------------------------------
UIParent = CreateFrame("Frame", "UIParent")
UIParent:SetSize(1920, 1080)
WorldFrame = CreateFrame("Frame", "WorldFrame")

MicroMenuContainer = CreateFrame("Frame", "MicroMenuContainer", UIParent)
MicroMenu = CreateFrame("Frame", "MicroMenu", MicroMenuContainer)
-- As Edit Mode leaves it by default: one row, left to right.
MicroMenu.isHorizontal = true
MicroMenu.layoutFramesGoingRight = true
MicroMenu.layoutFramesGoingUp = false
MicroMenu.layouts = 0

stub.microButtons = {}
stub.opened = {}
for i, name in ipairs({ "CharacterMicroButton", "ProfessionMicroButton", "SpellbookMicroButton",
    "TalentMicroButton", "LegacyMicroButton", "QuestLogMicroButton", "GuildMicroButton", "LFDMicroButton",
    "CollectionsMicroButton", "StoreMicroButton", "HelpMicroButton" }) do
    local b = CreateFrame("Button", name, MicroMenu)
    b.layoutIndex = i
    b:SetScript("OnClick", function() table.insert(stub.opened, name) end)
    stub.microButtons[i] = b
end
MicroMenu.numButtons = #stub.microButtons
MicroMenu.stride = MicroMenu.numButtons

-- MicroMenuMixin:Layout: the grid (only while shown), then anchored to its
-- container unless it's parented somewhere else.
function MicroMenu:Layout()
    if self:IsShown() then
        self.layouts = self.layouts + 1
        self.laidOut = {
            stride = self.stride, isHorizontal = self.isHorizontal,
            right = self.layoutFramesGoingRight, up = self.layoutFramesGoingUp,
        }
    end
    if self:GetParent() == MicroMenuContainer then
        self:ClearAllPoints()
        self:SetPoint("BOTTOMRIGHT", MicroMenuContainer, "BOTTOMRIGHT", 0, 0)
    end
end
function MicroMenuContainer:Layout()
    if MicroMenu:GetParent() ~= self then return end
    MicroMenu:Layout()
end
-- A vehicle's bar or a pet battle takes the bar, and gives it back.
function MicroMenu:OverrideMicroMenuPosition(parent, anchor, anchorTo, relAnchor, x, y, isStacked)
    self:SetParent(parent)
    self.isStacked = isStacked
    self.stride = isStacked and self.numButtons / 2 or self.numButtons
    self.isHorizontal, self.layoutFramesGoingRight, self.layoutFramesGoingUp = true, true, false
    self:Layout()
    self:ClearAllPoints()
    self:SetPoint(anchor, anchorTo, relAnchor, x, y)
end
function MicroMenu:ResetMicroMenuPosition()
    self:SetParent(MicroMenuContainer)
    self.stride = self.numButtons
    self.isHorizontal, self.layoutFramesGoingRight, self.layoutFramesGoingUp = true, true, false
    self:Layout()
end

-- Edit Mode ---------------------------------------------------------------
EventRegistry = { __callbacks = {} }
function EventRegistry:RegisterCallback(event, fn, owner)
    self.__callbacks[event] = self.__callbacks[event] or {}
    table.insert(self.__callbacks[event], fn)
end
function EventRegistry:TriggerEvent(event, ...)
    for _, fn in ipairs(self.__callbacks[event] or {}) do fn(...) end
end

EditModeManagerFrame = CreateFrame("Frame", "EditModeManagerFrame", UIParent)
EditModeManagerFrame.editModeActive = false
function EditModeManagerFrame:IsEditModeActive() return self.editModeActive end
-- As the game does: selection boxes first, then its other Edit Mode frames
-- (stub.brokenSetup: one of them errors, as when another addon has moved
-- Status Bar 2), then the event.
function EditModeManagerFrame:ShowSystemSelections() end
function EditModeManagerFrame:HideSystemSelections() end
function EditModeManagerFrame:EnterEditMode()
    self.editModeActive = true
    self:ShowSystemSelections()
    if stub.brokenSetup then error("attempt to call a nil value") end
    EventRegistry:TriggerEvent("EditMode.Enter")
end
function EditModeManagerFrame:ExitEditMode()
    self.editModeActive = false
    self:HideSystemSelections()
    EventRegistry:TriggerEvent("EditMode.Exit")
end
function EditModeManagerFrame:SelectSystem(frame) self.selected = frame end
function EditModeManagerFrame:ClearSelectedSystem()
    self.selected = nil
    stub.clearSelected = stub.clearSelected + 1
end
function EditModeManagerFrame:UpdateLayoutInfo(layoutInfo) self.layoutInfo = layoutInfo end
function EditModeManagerFrame:GetActiveLayoutInfo()
    return self.layoutInfo and self.layoutInfo.layouts[self.layoutInfo.activeLayout]
end
-- Loads a layout, as EDIT_MODE_LAYOUTS_UPDATED does.
function stub.UseLayout(name)
    EditModeManagerFrame:UpdateLayoutInfo({ layouts = { { layoutName = name } }, activeLayout = 1 })
end

MinimalSliderWithSteppersMixin = { Event = { OnValueChanged = "OnValueChanged" }, Label = { Right = 2 } }
function CreateMinimalSliderFormatter(_, fn) return fn end
function FormatPercentage(value) return math.floor(value * 100 + 0.5) .. "%" end

-- The rest of the game -----------------------------------------------------
GameTooltip = CreateFrame("Frame", "GameTooltip", UIParent)
function GameTooltip:SetOwner(owner) self.owner = owner; self.lines = {} end
function GameTooltip:SetText(t) self.lines = { t } end
function GameTooltip:AddLine(t) table.insert(self.lines, t) end
GameTooltip:Hide()

UISpecialFrames = {}
tinsert = table.insert
-- Escape: the game hides every shown frame in UISpecialFrames.
function stub.Escape()
    for _, name in ipairs(UISpecialFrames) do
        local f = _G[name]
        if f and f:IsShown() then f:Hide() end
    end
end

function hooksecurefunc(target, name, fn)
    if type(target) == "string" then
        target, name, fn = _G, target, name
    end
    local original = target[name]
    target[name] = function(...)
        local results = { original(...) }
        fn(...)
        return unpack(results)
    end
end

-- Portraits: which unit each texture shows, and how many times it's drawn.
stub.portraits = 0
function SetPortraitTexture(texture, unit)
    texture.__portrait = unit
    stub.portraits = stub.portraits + 1
end

C_AddOns = {}
function C_AddOns.GetAddOnMetadata(addon, field)
    return stub.metadata[addon] and stub.metadata[addon][field]
end
