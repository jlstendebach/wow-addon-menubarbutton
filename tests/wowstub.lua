-- A minimal WoW: Forever client: just enough to load the addon and drive it
-- from tests/test.py. Not the real client: anything here still needs
-- checking in game. Grow it as the addon uses more of the game, keeping each
-- piece as small as the tests need, and say in a comment what it stands in
-- for and any game quirk it copies.
local stub = {}
_G.__stub = stub

stub.metadata = {}       -- addon name -> { Version = ... } (C_AddOns.GetAddOnMetadata)
stub.items = {}          -- "item:<id>" -> { sellPrice = n, cached = bool, name = s }
stub.loadCallbacks = {}  -- "item:<id>" -> { fn, ... }
stub.timers = {}
stub.errors = {}         -- every error reported to geterrorhandler()
local eventFrames = {}

-- Frames and font strings ---------------------------------------------------
local FrameMethods = {}
FrameMethods.__index = FrameMethods
local FontMethods = {}
FontMethods.__index = FontMethods

function CreateFrame(_, name, parent, template)
    local f = setmetatable({ __shown = true, __parent = parent, __events = {}, __scripts = {}, __template = template },
        FrameMethods)
    if name then _G[name] = f end
    eventFrames[#eventFrames + 1] = f
    if template == "UIPanelScrollFrameTemplate" then
        -- The bar is a slider: the mouse wheel moves it, within its range,
        -- and it scrolls the frame. Its range is only what was last set
        -- (the game's template sets it when the scroll range changes).
        local bar = CreateFrame("Slider", nil, f)
        bar.__min, bar.__max, bar.__value = 0, 0, 0
        function bar:SetMinMaxValues(lo, hi) self.__min, self.__max = lo, hi end
        function bar:GetValue() return self.__value end
        function bar:SetValue(v)
            self.__value = math.max(self.__min, math.min(v, self.__max))
            f:SetVerticalScroll(self.__value)
        end
        function f:MouseWheel(delta) bar:SetValue(bar:GetValue() - delta * 20) end
        f.ScrollBar = bar
    end
    -- The window template's close button, which closes through HideUIPanel.
    if template == "ButtonFrameTemplate" then
        f.CloseButton = CreateFrame("Button", nil, f)
        f.CloseButton:SetScript("OnClick", function(self) HideUIPanel(self:GetParent()) end)
    end
    return f
end
-- Windows Escape closes: the game hides each one listed (CloseSpecialWindows).
UISpecialFrames = {}
function stub.PressEscape()
    for _, name in ipairs(UISpecialFrames) do
        local f = _G[name]
        if f and f:IsShown() then f:Hide() end
    end
end
-- The frame under the mouse: tests set stub.mouseFocus.
function GetMouseFoci() return { stub.mouseFocus } end
-- Like the modern client: HideUIPanel does nothing in combat.
function HideUIPanel(f)
    if not stub.inCombat then f:Hide() end
end
function FrameMethods:GetParent() return self.__parent end
function FrameMethods:Show() self.__shown = true end
function FrameMethods:Hide()
    local was = self.__shown
    self.__shown = false
    if was and self.__scripts.OnHide then self.__scripts.OnHide(self) end
end
function FrameMethods:SetShown(s) self.__shown = not not s end
function FrameMethods:IsShown() return self.__shown end
function FrameMethods:IsVisible()
    if not self.__shown then return false end
    if self.__parent and self.__parent.IsVisible then return self.__parent:IsVisible() end
    return true
end
function FrameMethods:RegisterEvent(e) self.__events[e] = true end
function FrameMethods:RegisterUnitEvent(e) self.__events[e] = true end
function FrameMethods:UnregisterEvent(e) self.__events[e] = nil end
function FrameMethods:UnregisterAllEvents() self.__events = {} end
function FrameMethods:SetScript(k, fn) self.__scripts[k] = fn end
function FrameMethods:GetScript(k) return self.__scripts[k] end
function FrameMethods:SetAllPoints(r) self.__allPoints = r end
function FrameMethods:EnableMouse(e) self.__mouse = e end
function FrameMethods:SetSize(w, h) self.__w, self.__h = w, h end
function FrameMethods:SetWidth(w) self.__w = w end
function FrameMethods:SetHeight(h) self.__h = h end
function FrameMethods:GetHeight() return self.__h or 0 end
-- __point is the first point set since ClearAllPoints.
function FrameMethods:SetPoint(point, ...)
    if self.__point == nil then self.__point = { point, ... } end
    -- Every point by name, for regions anchored on two sides.
    self.__points = self.__points or {}
    self.__points[point] = { point, ... }
end
function FrameMethods:ClearAllPoints() self.__point = nil; self.__points = nil end
function FrameMethods:SetText(t) self.__text = t end
function FrameMethods:HookScript(event, fn)
    local before = self.__scripts[event]
    self.__scripts[event] = function(...)
        if before then before(...) end
        fn(...)
    end
end
function FrameMethods:ClearFocus() self.__focused = false end
-- Dropdown menus (the game's menu system): the generator is kept, and
-- stub.Menu(dropdown) builds it into a list of { text, checked(), toggle() }.
FILTER = "Filter"
function FrameMethods:SetupMenu(generator) self.__menu = generator end
function FrameMethods:SetIsDefaultCallback(fn) self.__isDefault = fn end
function FrameMethods:SetDefaultCallback(fn) self.__default = fn end
-- Menu.ModifyMenu: another addon's (or our) callbacks for a menu's tag,
-- run after its generator, as Blizzard_Menu does. How an addon adds to the
-- game's own menus.
local menuModifiers = {}
Menu = {
    ModifyMenu = function(tag, fn)
        menuModifiers[tag] = menuModifiers[tag] or {}
        table.insert(menuModifiers[tag], fn)
    end,
}
-- A menu description as a generator fills it: its elements in order, each
-- { text, enabled, ... }, a divider as { divider = true }.
local function MenuDescription()
    local root = { items = {} }
    local function Add(item)
        item.enabled = true
        function item:SetEnabled(enabled) self.enabled = enabled end
        table.insert(root.items, item)
        return item
    end
    function root:SetTag(tag) self.tag = tag end
    function root:CreateButton(text, fn) return Add({ text = text, fn = fn }) end
    function root:CreateCheckbox(text, isSelected, setSelected)
        return Add({ text = text, checked = isSelected, toggle = setSelected })
    end
    function root:CreateRadio(text, isSelected, setSelected, data)
        return Add({ text = text, radio = true,
            checked = function() return isSelected(data) end, toggle = function() setSelected(data) end })
    end
    function root:CreateTitle(text) return Add({ text = text, title = true }) end
    function root:CreateDivider() return Add({ divider = true }) end
    return root
end
-- MenuUtil.CreateContextMenu keeps its generator in stub.menu (for
-- stub.Menu), and builds it at once, as the game does: the generator, then
-- the callbacks for its tag. The built description is stub.contextMenu.
MenuUtil = {
    CreateContextMenu = function(owner, generator)
        local menu = CreateFrame("Frame")
        menu.owner, menu.generator = owner, generator
        menu.__point = { "CURSOR" }
        stub.menu = menu
        local root = MenuDescription()
        generator(owner, root)
        for _, fn in ipairs(root.tag and menuModifiers[root.tag] or {}) do
            fn(owner, root, nil)
        end
        stub.contextMenu = root
        return menu
    end,
}
-- The last context menu's element with this text, or nil (its fn clicks it).
function stub.MenuItem(text)
    for _, item in ipairs(stub.contextMenu and stub.contextMenu.items or {}) do
        if item.text == text then return item end
    end
end
-- The last context menu's elements as text: "-" a divider, (text) grayed out.
function stub.MenuTexts()
    local out = {}
    for _, item in ipairs(stub.contextMenu and stub.contextMenu.items or {}) do
        out[#out + 1] = item.divider and "-" or (item.enabled and item.text or "(" .. item.text .. ")")
    end
    return out
end
function stub.Menu(dropdown)
    local root = MenuDescription()
    local generator = dropdown and dropdown.__menu or stub.menu.generator
    generator(dropdown, root)
    -- Dividers left out, as before: tests count and index the real items.
    local items = {}
    for _, item in ipairs(root.items) do
        if not item.divider then items[#items + 1] = item end
    end
    return items
end
-- Typing into an edit box: its text changes and OnTextChanged fires.
function FrameMethods:Type(text)
    self.__text = text
    if self.__scripts.OnTextChanged then self.__scripts.OnTextChanged(self, true) end
end
function FrameMethods:GetText() return self.__text end
function FrameMethods:SetEnabled(e) self.__enabled = not not e end
function FrameMethods:IsEnabled() return self.__enabled ~= false end
function FrameMethods:SetTitle(t) self.__title = t end
function FrameMethods:SetMultiLine(m) self.__multiLine = m end
function FrameMethods:SetFontObject() end
function FrameMethods:GetFont() return "Fonts\\ARIALN.TTF", 14, "" end
function FrameMethods:SetParent(parent) self.__parent = parent end
function FrameMethods:SetAutoFocus(f) end
function FrameMethods:SetNumeric(n) self.__numeric = n end
function FrameMethods:SetJustifyH(j) self.__justifyH = j end
function FrameMethods:SetTextInsets(l, r, t, b) self.__insets = { l, r, t, b } end
function FrameMethods:SetMaxLetters(n) self.__maxLetters = n end
function FrameMethods:SetFocus() self.__focused = true end
function FrameMethods:HighlightText() self.__highlighted = true end
function FrameMethods:SetMovable(m) self.__movable = m end
function FrameMethods:SetClampedToScreen() end
function FrameMethods:RegisterForDrag(...) self.__drag = { ... } end
function FrameMethods:SetUserPlaced(u) self.__userPlaced = u end
-- Dragging: StartMoving, then the stub moves the frame to stub.dragTo = { left, top }.
function FrameMethods:StartMoving() self.__moving = true end
-- Like the game, a moved frame is left anchored by its center.
function FrameMethods:StopMovingOrSizing()
    self.__moving = false
    if stub.dragTo then self.__left, self.__top = stub.dragTo[1], stub.dragTo[2] end
    self.__point = { "CENTER", UIParent, "BOTTOMLEFT", self.__left or 0, self.__top or 0 }
end
function FrameMethods:GetLeft() return self.__left or 10 end
function FrameMethods:GetTop() return self.__top end
function FrameMethods:GetBottom() return self.__bottom or 20 end
function FrameMethods:GetWidth() return self.__w or 100 end
function FrameMethods:GetEffectiveScale() return 1 end
function FrameMethods:GetCenter() return self.__centerX, self.__centerY end
function FrameMethods:SetFrameStrata(s) self.__strata = s end
function FrameMethods:GetFrameStrata()
    if self.__strata then return self.__strata end
    return self.__parent and self.__parent.GetFrameStrata and self.__parent:GetFrameStrata() or "MEDIUM"
end
-- Brought to the front of its strata: above every other frame's level.
stub.topLevel = 100
function FrameMethods:Raise() stub.topLevel = stub.topLevel + 10; self.__level = stub.topLevel; self.__raised = (self.__raised or 0) + 1 end
function FrameMethods:SetToplevel(t) self.__toplevel = t end
-- Over everything, unless a test says otherwise (__mouseOver = false).
function FrameMethods:IsMouseOver() return self.__mouseOver ~= false end
function FrameMethods:SetAlpha(a) self.__alpha = a end
function FrameMethods:GetAlpha() return self.__alpha or 1 end
function FrameMethods:SetScrollChild(child) self.__scrollChild = child end
function FrameMethods:GetScrollChild() return self.__scrollChild end
function FrameMethods:SetVerticalScroll(v) self.__scroll = v end
function FrameMethods:GetVerticalScroll() return self.__scroll or 0 end
function FrameMethods:RegisterForClicks(...) self.__clicks = { ... } end
function FrameMethods:SetHighlightTexture() end
function FrameMethods:SetMotionScriptsWhileDisabled() end
function FrameMethods:SetNormalTexture(t) self.__normal = t end
function FrameMethods:SetPushedTexture(t) self.__pushed = t end
function FrameMethods:SetCheckedTexture() end
function FrameMethods:SetChecked(c) self.__checked = not not c end
function FrameMethods:GetChecked() return self.__checked end
function FrameMethods:GetTextWidth() return #(self.__text or "") * 6 end
function DynamicResizeButton_Resize(button) button:SetWidth(button:GetTextWidth() + 40) end
function FrameMethods:LockHighlight() self.__lit = true end
function FrameMethods:UnlockHighlight() self.__lit = false end
function FrameMethods:SetAttribute(k, v) self.__attrs = self.__attrs or {}; self.__attrs[k] = v end
function FrameMethods:GetAttribute(k) return self.__attrs and self.__attrs[k] end
function stub.Drag(f, left, top)
    stub.dragTo = { left, top }
    f.__scripts.OnDragStart(f)
    f.__scripts.OnDragStop(f)
    stub.dragTo = nil
end
function FrameMethods:Click(...)
    if not self:IsEnabled() then return end
    if self.__scripts.PreClick then self.__scripts.PreClick(self, ...) end
    if self.__scripts.OnClick then self.__scripts.OnClick(self, ...) end
    if self.__scripts.PostClick then self.__scripts.PostClick(self, ...) end
end
function FrameMethods:SetFrameLevel(l) self.__level = l end
function FrameMethods:GetFrameLevel() return self.__level or 1 end
function FrameMethods:CreateTexture()
    local t = setmetatable({ __shown = true, __parent = self, __text = "" }, FontMethods)
    t.SetColorTexture = function(tex, ...) tex.__color = { ... } end
    t.SetHeight = function(tex, h) tex.__h = h end
    t.SetSize = function(tex, w, h) tex.__w, tex.__h = w, h end
    t.GetHeight = function(tex) return tex.__h or 0 end
    t.SetTexture = function(tex, path) tex.__texture = path end
    t.SetBlendMode = function(tex, mode) tex.__blend = mode end
    t.SetSnapToPixelGrid = function(tex, snap) tex.__snap = snap end
    t.SetTexelSnappingBias = function(tex, bias) tex.__texelBias = bias end
    t.SetVertexColor = function(tex, ...) tex.__vertexColor = { ... } end
    t.SetTexCoord = function(tex, ...) tex.__texCoord = { ... } end
    t.SetAtlas = function(tex, atlas) tex.__atlas = atlas end
    t.SetAlpha = function(tex, a) tex.__alpha = a end
    return t
end
-- Lines (CreateLine): a texture with two end points.
function FrameMethods:CreateLine()
    local l = self:CreateTexture()
    l.SetThickness = function(line, t) line.__thickness = t end
    l.SetSnapToPixelGrid = function(line, snap) line.__snap = snap end
    l.SetTexelSnappingBias = function(line, bias) line.__snapBias = bias end
    l.SetStartPoint = function(line, ...) line.__start = { ... } end
    l.SetEndPoint = function(line, ...) line.__end = { ... } end
    return l
end
function FrameMethods:CreateFontString()
    return setmetatable({ __shown = true, __parent = self, __text = "" }, FontMethods)
end

function FontMethods:SetText(t) self.__text = t or "" end
function FontMethods:GetText() return self.__text end
function FontMethods:SetJustifyH() end
function FontMethods:SetFontObject() end
-- The small fonts the addon uses are 10 point.
function FontMethods:GetFont() return "Fonts\\FRIZQT__.TTF", 10, "" end
function FontMethods:SetTextColor(r, g, b) self.__color = { r, g, b } end
function FontMethods:SetWordWrap() end
function FontMethods:SetAllPoints(target) self.__point = { "ALL", target } end
function FontMethods:SetDesaturated(d) self.__desaturated = d end
function FontMethods:SetWidth(w) self.__w = w end
function FontMethods:GetWidth() return self.__w or 0 end
function FontMethods:GetLeft() return self.__left or 20 end
function FontMethods:GetRight() return self:GetLeft() + self:GetWidth() end
-- Roughly 5 per character, color codes left out; an inline texture is as
-- wide as it's drawn (|Tpath:height:width|t; 0 means the font's height, 12).
local function TextureWidth(spec)
    local height, width = spec:match("^[^:]*:?(%d*):?(%d*)")
    height, width = tonumber(height) or 0, tonumber(width) or 0
    if width == 0 then width = height end
    return width == 0 and 12 or width
end
function stub.TextWidth(text)
    local textures = 0
    local plain = (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T(.-)|t", function(spec)
        textures = textures + TextureWidth(spec)
        return ""
    end)
    return #plain * 5 + textures
end
function FontMethods:GetStringWidth() return stub.TextWidth(self.__text) end
function FontMethods:GetUnboundedStringWidth() return stub.TextWidth(self.__text) end
function FontMethods:GetStringHeight() return 12 end
function FontMethods:ClearAllPoints() self.__point = nil; self.__points = nil end
function FontMethods:SetShown(s) self.__shown = not not s end
-- __point is the last point set; __points every point by name.
function FontMethods:SetPoint(point, ...)
    self.__point = { point, ... }
    self.__points = self.__points or {}
    self.__points[point] = { point, ... }
end
function FontMethods:Show() self.__shown = true end
function FontMethods:Hide() self.__shown = false end
function FontMethods:IsShown() return self.__shown end
function FontMethods:IsVisible() return self.__shown and self.__parent:IsVisible() end

function stub.Fire(event, ...)
    for _, f in ipairs(eventFrames) do
        if f.__events[event] and f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, ...) end
    end
end

-- Timers run in time order as time advances. RunTimers advances one second.
stub.now = 0
function stub.Advance(seconds)
    local target = stub.now + seconds
    while true do
        local best, bestIndex
        for i, t in ipairs(stub.timers) do
            if t.at <= target and (best == nil or t.at < best.at) then best, bestIndex = t, i end
        end
        if best == nil then break end
        table.remove(stub.timers, bestIndex)
        stub.now = best.at
        best.fn()
    end
    stub.now = target
end
function stub.RunTimers() stub.Advance(1) end

-- Tooltip -------------------------------------------------------------------
GameTooltip = { lines = {}, shown = false }
function GameTooltip:SetOwner(owner, anchor) self.owner = owner; self.anchor = anchor; self.point = nil; self.lines = {} end
function GameTooltip:ClearAllPoints() self.point = nil end
stub.cursorX = 0
function GetCursorPosition() return stub.cursorX, stub.cursorY or 0 end
function GameTooltip:SetPoint(...) self.point = { ... } end
function GameTooltip:SetText(t) self.lines = { { left = t } } end
function GameTooltip:AddLine(t) self.lines[#self.lines + 1] = { left = t } end
function GameTooltip:AddDoubleLine(l, r) self.lines[#self.lines + 1] = { left = l, right = r } end
function GameTooltip:Show() self.shown = true end
function GameTooltip:Hide() self.shown = false; self.owner = nil end
function GameTooltip:IsOwned(f) return self.shown and self.owner == f end

-- Globals -------------------------------------------------------------------
function hooksecurefunc(tbl, name, hook)
    if type(tbl) == "string" then tbl, name, hook = _G, tbl, name end
    local orig = tbl[name]
    tbl[name] = function(...)
        local r = { orig(...) }
        hook(...)
        return unpack(r)
    end
end

function geterrorhandler()
    return function(msg) stub.errors[#stub.errors + 1] = tostring(msg) end
end

C_AddOns = { GetAddOnMetadata = function(addon, key) return stub.metadata[addon] and stub.metadata[addon][key] end }
-- Atlases the client has (C_Texture.GetAtlasInfo).
stub.atlases = {}
C_Texture = { GetAtlasInfo = function(atlas) return stub.atlases[atlas] end }
-- Sizes in whole screen pixels: here just recorded (__pixelHeight) and set
-- as given, the stub having no screen.
PixelUtil = {
    SetHeight = function(region, height, minPixels)
        region.__pixelHeight = { height, minPixels }
        region:SetHeight(height)
    end,
}
C_Timer = { After = function(seconds, fn) stub.timers[#stub.timers + 1] = { at = stub.now + seconds, fn = fn } end }
SlashCmdList = {}
stub.money = 1000000
function GetMoney() return stub.money end
stub.playerName, stub.realm = "Tester", "Stubrealm"
-- On Forever both of these give the character's surname after the name
-- (stub.surname), not the realm.
function UnitName(unit) if unit == "player" then return stub.playerName, stub.surname end end
function GetRealmName() return stub.realm end
function UnitFullName(unit) if unit == "player" then return stub.playerName, stub.surname end end
function GetTime() return stub.now end
function time() return 1700000000 end
date = os.date
stub.inCombat = false
function InCombatLockdown() return stub.inCombat end
function IsShiftKeyDown() return stub.shift end
function IsControlKeyDown() return stub.ctrl end
-- Chat output, kept for tests.
stub.printed = {}
local rawPrint = print
function print(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
    stub.printed[#stub.printed + 1] = table.concat(parts, " ")
    rawPrint(...)
end
function GetCVarBool() return false end
function ButtonFrameTemplate_HidePortrait() end

-- Items ---------------------------------------------------------------------
-- stub.items["item:<id>"]: an item the client knows; cached = false until
-- stub.LoadItem(link), as when the game hasn't sent its info yet.
stub.bags = {}           -- itemID -> count in bags
local function ToLink(x) return type(x) == "number" and ("item:" .. x) or x end
C_Item = {
    GetItemInfo = function(x)
        local item = stub.items[ToLink(x)]
        if item == nil or not item.cached then return nil end
        return item.name or ToLink(x), item.link or ToLink(x), item.quality or 1, 1, 0, "", "", 1, "", item.icon or 0, item.sellPrice or 0
    end,
    GetItemInfoInstant = function(x)
        local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
        return id, "", "", "", "icon" .. tostring(id)
    end,
    GetItemCount = function(id) return stub.bags[id] or 0 end,
}
Item = {}
function Item:CreateFromItemLink(link)
    return { ContinueOnItemLoad = function(_, fn)
        local item = stub.items[link]
        if item and item.cached then fn() return end
        stub.loadCallbacks[link] = stub.loadCallbacks[link] or {}
        table.insert(stub.loadCallbacks[link], fn)
    end }
end
function Item:CreateFromItemID(id) return Item:CreateFromItemLink("item:" .. id) end
-- The game sends an item's info: it's cached, and whoever waited is told.
function stub.LoadItem(link)
    local item = stub.items[link]
    if item then item.cached = true end
    for _, fn in ipairs(stub.loadCallbacks[link] or {}) do fn() end
    stub.loadCallbacks[link] = nil
end

-- =============================================================================
-- Menu Bar Button's pieces, on top of the template's stub above: frames that
-- know their children, scale and anchors (the drawer is the button's child,
-- scaled back by its size), visibility that reaches every frame inside
-- (hiding UIParent closes the drawer), hooks run after a script, the mouse
-- over one frame at a time, and the game's micro menu and Edit Mode as
-- their own code has them (Blizzard_MicroMenu and Blizzard_EditMode, build
-- 1.60.1 (71139): docs/architecture.md, "The game's code we rely on").
-- =============================================================================

stub.mouseOver = nil      -- the frame the mouse is over (IsMouseOver)
stub.clearSelected = 0    -- times EditModeManagerFrame:ClearSelectedSystem ran
tinsert = table.insert

local Frame = getmetatable(CreateFrame("Frame")).__index
local Font = getmetatable(Frame.CreateFontString({})).__index
function Font:SetSize(w, h) self.__w, self.__h = w, h end

-- Every frame made from here on: its children listed on its parent, its own
-- scale, its anchors in order, hooks kept apart from its scripts, and the
-- game templates below applied.
local frames = {}
local baseCreateFrame = CreateFrame
function CreateFrame(kind, name, parent, template)
    local f = baseCreateFrame(kind, name, parent, template)
    f.__kind, f.__children, f.__hooks, f.__scale, f.__anchors = kind, {}, {}, 1, {}
    if parent and parent.__children then table.insert(parent.__children, f) end
    frames[#frames + 1] = f
    if template and stub.templates[template] then stub.templates[template](f) end
    return f
end

function Frame:SetParent(p)
    if self.__parent and self.__parent.__children then
        for i, c in ipairs(self.__parent.__children) do
            if c == self then table.remove(self.__parent.__children, i) break end
        end
    end
    self.__parent = p
    if p and p.__children then table.insert(p.__children, self) end
end
function Frame:GetChildren() return unpack(self.__children or {}) end

-- OnShow and OnHide run for the frame and every shown frame inside it, as
-- they come and go from the screen.
local function Each(f, event)
    f:__Run(event)
    for _, c in ipairs(f.__children or {}) do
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

-- A script and the hooks on it (HookScript runs after the script; SetScript
-- drops them, as in the game).
function Frame:SetScript(event, fn) self.__scripts[event] = fn; self.__hooks[event] = nil end
function Frame:HookScript(event, fn)
    self.__hooks[event] = self.__hooks[event] or {}
    table.insert(self.__hooks[event], fn)
end
function Frame:__Run(event, ...)
    if self.__scripts[event] then self.__scripts[event](self, ...) end
    for _, fn in ipairs(self.__hooks and self.__hooks[event] or {}) do fn(self, ...) end
end
function Frame:Click(...)
    if not self:IsEnabled() then return end
    self:__Run("PreClick", ...)
    self:__Run("OnClick", ...)
    self:__Run("PostClick", ...)
end

-- The mouse is over stub.mouseOver and every frame it's inside.
function Frame:IsMouseOver()
    local f = stub.mouseOver
    while f do
        if f == self then return true end
        f = f.__parent
    end
    return false
end

function Frame:SetScale(s) self.__scale = s end
function Frame:GetScale() return self.__scale or 1 end
function Frame:GetEffectiveScale()
    local s, f = 1, self
    while f do s = s * (f.__scale or 1); f = f.__parent end
    return s
end

-- Anchors in the order set. SetPoint("TOP", 0, -15) anchors to the parent.
function Frame:ClearAllPoints() self.__anchors = {} end
function Frame:SetPoint(point, relativeTo, relativePoint, x, y)
    if type(relativeTo) == "number" then
        relativeTo, relativePoint, x, y = self.__parent, point, relativeTo, relativePoint
    end
    table.insert(self.__anchors, { point, relativeTo or self.__parent, relativePoint or point, x or 0, y or 0 })
end
function Frame:SetAllPoints(other) self.__anchors = { { "ALL", other or self.__parent } } end
function Frame:GetPoint(i)
    local p = self.__anchors[i or 1]
    if p then return p[1], p[2], p[3], p[4], p[5] end
end
function Frame:GetNumPoints() return #self.__anchors end

-- Centers, in the frame's own units: anchored by its center to UIParent's
-- center, or to its bottom left (where the template's drag leaves a frame).
function Frame:GetCenter()
    if self == UIParent then return self.__w / 2, self.__h / 2 end
    local s = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local p = self.__anchors[1]
    assert(p and p[1] == "CENTER" and p[2] == UIParent, "GetCenter: stub only knows CENTER on UIParent")
    if p[3] == "BOTTOMLEFT" then return p[4], p[5] end
    return UIParent.__w / 2 / s + p[4], UIParent.__h / 2 / s + p[5]
end
-- Like the game, a moved frame is left anchored by its center; the stub
-- moves it to stub.dragTo = { x, y } (its center, from the bottom left).
function Frame:StopMovingOrSizing()
    self.__moving = false
    if stub.dragTo then
        self.__anchors = { { "CENTER", UIParent, "BOTTOMLEFT", stub.dragTo[1], stub.dragTo[2] } }
    end
end

-- Textures a frame made, in order (tests look at them).
local baseCreateTexture = Frame.CreateTexture
function Frame:CreateTexture(...)
    local texture = baseCreateTexture(self, ...)
    self.__textures = self.__textures or {}
    table.insert(self.__textures, texture)
    return texture
end

function stub.Listening(event)
    for _, f in ipairs(frames) do
        if f.__events[event] then return true end
    end
    return false
end

-- A click on a frame.
function stub.Click(f, mouse)
    f:Click(mouse or "LeftButton")
end

-- A mouse press anywhere: over a frame (or the world, with nil), as the
-- game sends GLOBAL_MOUSE_DOWN before the click.
function stub.MouseDown(over)
    stub.mouseOver = over
    stub.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
end

function GameTooltip:IsShown() return self.shown end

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

-- Portraits: which unit each texture shows, and how many times it's drawn.
stub.portraits = 0
function SetPortraitTexture(texture, unit)
    texture.__portrait = unit
    stub.portraits = stub.portraits + 1
end

