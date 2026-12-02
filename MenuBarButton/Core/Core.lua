-- Menu Bar Button: what every part of the addon shares: the in-game text
-- (L) and the version. Shared helpers go here too, on the addon's own
-- table, and are listed under Core in docs/architecture.md's public APIs.

local ADDON_NAME, ns = ...

-- The addon's table, private to its files (each gets it from ns): no global,
-- so no other addon or macro can reach into it. The only globals are what
-- the game needs by name: the saved variable and named frames.
local MenuBarButton = {}
ns.MenuBarButton = MenuBarButton

MenuBarButton.VERSION = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")

-- Text shown in game. Reset comes from the game's own strings, so it matches
-- its Edit Mode (and its language).
MenuBarButton.L = {
    TITLE = "Menu Bar Button",
    TOOLTIP = "Menu",
    TOOLTIP_HELP = "Click to open the menu bar.",
    SIZE = "Button Size",
    RESET_POSITION = HUD_EDIT_MODE_RESET_POSITION or "Reset To Default Position",
}
