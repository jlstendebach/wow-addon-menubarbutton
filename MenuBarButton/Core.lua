-- Menu Bar Button: what the addon's files share. The in-game text (L), and
-- where the button is and how big, saved for each Edit Mode layout.

local ADDON_NAME, ns = ...

-- The addon's table, private to its files (each gets it from ns): no global,
-- so no other addon or macro can reach into it. The only globals are what
-- the game needs by name: the saved variable and named frames.
local MenuBarButton = {}
ns.MenuBarButton = MenuBarButton

MenuBarButton.VERSION = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")

-- Text shown in game. The Edit Mode words come from the game's own strings
-- where it has them, so they match its Edit Mode (and its language).
MenuBarButton.L = {
    TITLE = "Menu Bar Button",
    TOOLTIP = "Menu",
    TOOLTIP_HELP = "Click to open the menu bar.",
    SIZE = HUD_EDIT_MODE_SETTING_MICRO_MENU_SIZE or "Size",
    RESET_POSITION = HUD_EDIT_MODE_RESET_POSITION or "Reset To Default Position",
}

-- Where the button starts, and how big it can be (the menu bar's own Edit
-- Mode size range, so the two feel alike).
MenuBarButton.DEFAULT = { x = 0, y = 0, scale = 1 }
MenuBarButton.MIN_SCALE = 0.7
MenuBarButton.MAX_SCALE = 2
MenuBarButton.SCALE_STEP = 0.05

-- Each Edit Mode layout keeps its own place and size, as the game's own
-- frames do. Saved for the account, by layout name.
local function Layouts()
    MenuBarButtonDB = MenuBarButtonDB or {}
    MenuBarButtonDB.layouts = MenuBarButtonDB.layouts or {}
    return MenuBarButtonDB.layouts
end

-- The active Edit Mode layout's name. Before Edit Mode has its layouts (or
-- if it ever isn't there), one shared place.
function MenuBarButton.LayoutName()
    local manager = EditModeManagerFrame
    local info = manager and manager.GetActiveLayoutInfo and manager:GetActiveLayoutInfo()
    return info and info.layoutName or "Default"
end

-- The button's place and size in the active layout: x and y are its
-- center's offset from the screen's center, in UIParent's units, so a size
-- change keeps it where it is.
function MenuBarButton.GetPlacement()
    local saved = Layouts()[MenuBarButton.LayoutName()]
    local default = MenuBarButton.DEFAULT
    if saved == nil then
        return default.x, default.y, default.scale
    end
    return saved.x or default.x, saved.y or default.y, saved.scale or default.scale
end

function MenuBarButton.SetPlacement(x, y, scale)
    Layouts()[MenuBarButton.LayoutName()] = { x = x, y = y, scale = scale }
end

-- Back to the middle of the screen, keeping its size.
function MenuBarButton.ResetPosition()
    local _, _, scale = MenuBarButton.GetPlacement()
    MenuBarButton.SetPlacement(MenuBarButton.DEFAULT.x, MenuBarButton.DEFAULT.y, scale)
end
