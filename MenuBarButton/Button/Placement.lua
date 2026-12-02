-- Where the button is and how big, saved for each Edit Mode layout (the
-- Button module's saved data: MenuBarButtonDB.layouts, for the account).

local _, ns = ...
local MenuBarButton = ns.MenuBarButton

local Placement = {}
MenuBarButton.Placement = Placement

-- Where the button starts, and how big it can be (the same range as the menu
-- bar's own Edit Mode size).
Placement.DEFAULT = { x = 0, y = 0, scale = 1 }
Placement.MIN_SCALE = 0.7
Placement.MAX_SCALE = 2
Placement.SCALE_STEP = 0.05

-- Each Edit Mode layout keeps its own place and size, as the game's own
-- frames do. Saved for the account, by layout name.
local function Layouts()
    MenuBarButtonDB = MenuBarButtonDB or {}
    MenuBarButtonDB.layouts = MenuBarButtonDB.layouts or {}
    return MenuBarButtonDB.layouts
end

-- The active Edit Mode layout's name. Before Edit Mode has its layouts (or
-- if it ever isn't there), one shared place.
function Placement.LayoutName()
    local manager = EditModeManagerFrame
    local info = manager and manager.GetActiveLayoutInfo and manager:GetActiveLayoutInfo()
    return info and info.layoutName or "Default"
end

-- The button's place and size in the active layout: x and y are its
-- center's offset from the screen's center, in UIParent's units, so a size
-- change keeps it where it is.
function Placement.Get()
    local saved = Layouts()[Placement.LayoutName()]
    local default = Placement.DEFAULT
    if saved == nil then
        return default.x, default.y, default.scale
    end
    return saved.x or default.x, saved.y or default.y, saved.scale or default.scale
end

function Placement.Set(x, y, scale)
    Layouts()[Placement.LayoutName()] = { x = x, y = y, scale = scale }
end

-- Back to the middle of the screen, keeping its size.
function Placement.Reset()
    local _, _, scale = Placement.Get()
    Placement.Set(Placement.DEFAULT.x, Placement.DEFAULT.y, scale)
end
