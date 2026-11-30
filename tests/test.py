"""Loads Menu Bar Button into a stubbed WoW client (real Lua 5.1) and checks
the drawer and the Edit Mode settings.

The stub (wowstub.lua) is modelled on the game's own micro menu and Edit Mode
code, but it is not the client: anything here still needs checking in game.

    pip install lupa
    python tests/test.py
"""
import pathlib
import re
import sys

from lupa import lua51

ADDON = pathlib.Path(__file__).resolve().parent.parent / "MenuBarButton"
HERE = pathlib.Path(__file__).resolve().parent
TOC = (ADDON / "MenuBarButton.toc").read_text()
FILES = [f.replace("\\", "/") for f in re.findall(r"^([\w\\]+\.lua)\s*$", TOC, re.M)]
TOC_VERSION = re.search(r"^## Version: (.+)$", TOC, re.M).group(1).strip()

results = []


def check(label, cond):
    results.append((label, bool(cond)))
    print(("PASS " if cond else "FAIL ") + label)


ADDED_GLOBALS = set()


def client(before_load="", after_load="", login=True):
    """A fresh client with the addon loaded. before_load runs after the stub
    and before the addon; after_load before PLAYER_LOGIN (saved data)."""
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute((HERE / "wowstub.lua").read_text())
    lua.execute('__stub.metadata.MenuBarButton = { Version = "%s" }' % TOC_VERSION)
    lua.execute(before_load)
    lua.execute("ns = {} __added = {} __before = {} for k in pairs(_G) do __before[k] = true end")
    for name in FILES:
        source = (ADDON / name).read_text()
        chunk = lua.eval("loadstring")(source, "@" + name)
        if chunk is None:
            raise SyntaxError(name)
        chunk("MenuBarButton", lua.eval("ns"))
    lua.execute("for k in pairs(_G) do if not __before[k] then __added[k] = true end end")
    ADDED_GLOBALS.update(lua.eval("__added").keys())
    lua.execute(after_load)
    if login:
        lua.execute('__stub.Fire("PLAYER_LOGIN")')
    lua.execute("MBB = ns.MenuBarButton  EM = MBB.EditMode._test")
    return lua


def ev(lua, expr):
    return lua.eval(expr)


def run(lua, code):
    lua.execute(code)


# --- Load ---------------------------------------------------------------------
lua = client()
check("loads, with a button named MenuBarButton", ev(lua, "MenuBarButton ~= nil and MenuBarButton == MBB.Button"))
check("starts in the middle of the screen at full size",
      ev(lua, "select(1, MenuBarButton:GetPoint()) == 'CENTER' and select(4, MenuBarButton:GetPoint()) == 0 "
              "and select(5, MenuBarButton:GetPoint()) == 0 and MenuBarButton:GetScale() == 1"))
minis = ev(lua, "(function() local t = {} for _, x in ipairs(MenuBarButton.__textures) do "
                "if x.__atlas then t[#t + 1] = x.__atlas end end return t end)()")
check("the picture is four of the menu bar's own buttons",
      list(minis.values()) == ["UI-HUD-MicroMenu-Questlog-Up", "UI-HUD-MicroMenu-SpellbookAbilities-Up",
                               "UI-HUD-MicroMenu-Collections-Up", "UI-HUD-MicroMenu-GameMenu-Up"])
check("each keeps its art's shape and fits its quarter",
      ev(lua, "(function() for _, x in ipairs(MenuBarButton.__textures) do if x.__atlas then "
              "if math.abs(x.__w / x.__h - 32 / 40) > 1e-9 or x.__h > (40 - 4 - 1) / 2 + 1e-9 then return false end "
              "end end return true end)()"))
run(lua, "MenuBarButton:__Run('OnMouseDown')")
check("pressing dims them", ev(lua, "MenuBarButton.__textures[1].__dim == 0.7"))
run(lua, "MenuBarButton:__Run('OnMouseUp')")
check("letting go brings them back", ev(lua, "MenuBarButton.__textures[1].__dim == 1"))
check("the addon list shows a cog", "## IconTexture: Interface\\Icons\\INV_Misc_Gear_01" in TOC)
nomini = client(before_load="__stub.noAtlases = true")
check("without the menu bar's art, the button shows a cog",
      ev(nomini, "(function() for _, x in ipairs(MenuBarButton.__textures) do "
                 "if x.__file == 'Interface\\\\Icons\\\\INV_Misc_Gear_01' then return true end end end)()"))
check("the drawer starts closed", ev(lua, "not MBB.Drawer.IsOpen() and not MenuBarButtonDrawer:IsShown()"))
check("Escape knows the drawer", ev(lua, "UISpecialFrames[1] == 'MenuBarButtonDrawer'"))

run(lua, "MenuBarButton:__Run('OnEnter')")
check("hovering shows a tooltip", ev(lua, "GameTooltip.owner == MenuBarButton and GameTooltip.lines[1] == MBB.L.TOOLTIP"
                                         " and GameTooltip.lines[2] == MBB.L.TOOLTIP_HELP"))

# --- Taking the bar --------------------------------------------------------------
check("at login the drawer takes the game's menu bar", ev(lua, "MicroMenu:GetParent() == MenuBarButtonDrawer"))
check("so the bar's usual place is empty and hidden", ev(lua, "not MicroMenuContainer:IsShown()"))
check("and the bar only shows in the drawer", ev(lua, "MicroMenu:IsShown() and not MicroMenu:IsVisible()"))
check("laid out up to four a row, left to right, growing up",
      ev(lua, "MicroMenu.laidOut.stride == 4 and MicroMenu.laidOut.isHorizontal and MicroMenu.laidOut.right "
              "and MicroMenu.laidOut.up"))
check("its bottom right beside the button's bottom left",
      ev(lua, "select(1, MicroMenu:GetPoint()) == 'BOTTOMRIGHT' and select(2, MicroMenu:GetPoint()) == MenuBarButton "
              "and select(3, MicroMenu:GetPoint()) == 'BOTTOMLEFT' and select(4, MicroMenu:GetPoint()) < 0 "
              "and select(5, MicroMenu:GetPoint()) == 0"))

# --- Opening ------------------------------------------------------------------
run(lua, "__stub.MouseDown(MenuBarButton) __stub.Click(MenuBarButton)")
check("clicking the button opens the drawer", ev(lua, "MBB.Drawer.IsOpen() and MicroMenu:IsVisible()"))
check("the bar's usual place stays hidden", ev(lua, "not MicroMenuContainer:IsShown()"))
check("the button stays lit while it's open", ev(lua, "MenuBarButton.__locked"))
check("listens for clicks elsewhere while open", ev(lua, "__stub.Listening('GLOBAL_MOUSE_DOWN')"))
check("the tooltip goes away on clicking", ev(lua, "not GameTooltip:IsShown()"))

# --- Closing: the button again ------------------------------------------------
run(lua, "__stub.MouseDown(MenuBarButton) __stub.Click(MenuBarButton)")
check("clicking the button again closes it", ev(lua, "not MBB.Drawer.IsOpen() and not MicroMenu:IsVisible()"))
check("the drawer keeps the bar", ev(lua, "MicroMenu:GetParent() == MenuBarButtonDrawer and not MicroMenuContainer:IsShown()"))
check("the button isn't lit once closed", ev(lua, "not MenuBarButton.__locked"))
check("and stops listening for clicks", ev(lua, "not __stub.Listening('GLOBAL_MOUSE_DOWN')"))

# --- Closing: choosing a menu button -------------------------------------------
run(lua, "MBB.Drawer.Open() __stub.MouseDown(QuestLogMicroButton)")
check("pressing a menu button doesn't close it before its click", ev(lua, "MBB.Drawer.IsOpen()"))
run(lua, "__stub.Click(QuestLogMicroButton)")
check("choosing a menu button does what it does", ev(lua, "__stub.opened[#__stub.opened] == 'QuestLogMicroButton'"))
check("and closes the drawer", ev(lua, "not MBB.Drawer.IsOpen()"))
check("each menu button is hooked once", ev(lua, "#(CharacterMicroButton.__hooks.OnClick) == 1"))

# --- Closing: anywhere else ------------------------------------------------------
run(lua, "MBB.Drawer.Open() __stub.MouseDown(MicroMenu)")
check("clicking inside the drawer (between buttons) keeps it open", ev(lua, "MBB.Drawer.IsOpen()"))
run(lua, "__stub.MouseDown(nil)")
check("clicking the game world closes it", ev(lua, "not MBB.Drawer.IsOpen()"))
run(lua, "MBB.Drawer.Open() __stub.MouseDown(GameTooltip)")
check("clicking another frame closes it", ev(lua, "not MBB.Drawer.IsOpen()"))

# --- Closing: Escape, hiding the UI -------------------------------------------
run(lua, "MBB.Drawer.Open() __stub.Escape()")
check("Escape closes it", ev(lua, "not MBB.Drawer.IsOpen() and not __stub.Listening('GLOBAL_MOUSE_DOWN')"))
run(lua, "MBB.Drawer.Open() UIParent:Hide()")
check("hiding the UI (Alt+Z) closes it", ev(lua, "not MBB.Drawer.IsOpen() and not __stub.Listening('GLOBAL_MOUSE_DOWN')"))
run(lua, "UIParent:Show()")

# --- Edit Mode settings for the bar --------------------------------------------
run(lua, "MicroMenu.layoutFramesGoingUp = false MicroMenu.isHorizontal = false MBB.Drawer.Open()")
check("opening lays the bar out again (Edit Mode sets its orientation on load)",
      ev(lua, "MicroMenu.laidOut.up and MicroMenu.laidOut.isHorizontal and MicroMenu.laidOut.stride == 4"))
run(lua, "MBB.Drawer.Close()")

# --- Vehicles and pet battles --------------------------------------------------
run(lua, "MBB.Drawer.Open() vehicle = CreateFrame('Frame', nil, UIParent) "
         "MicroMenu:OverrideMicroMenuPosition(vehicle, 'BOTTOMLEFT', vehicle, 'BOTTOMLEFT', 0, 0, true)")
check("a vehicle taking the bar closes the drawer", ev(lua, "not MBB.Drawer.IsOpen() and not MenuBarButtonDrawer:IsShown()"))
check("and leaves the bar where the game put it",
      ev(lua, "MicroMenu:GetParent() == vehicle and MicroMenu.isStacked and MicroMenu:IsVisible()"))
run(lua, "__stub.Click(MenuBarButton)")
check("the button doesn't open an empty drawer meanwhile", ev(lua, "not MBB.Drawer.IsOpen() and MicroMenu:GetParent() == vehicle"))
run(lua, "MicroMenu:ResetMicroMenuPosition()")
check("when the game gives the bar back, the drawer takes it again",
      ev(lua, "MicroMenu:GetParent() == MenuBarButtonDrawer and not MicroMenu:IsVisible() "
              "and MicroMenu.laidOut.stride == 4 and MicroMenu.laidOut.up"))
run(lua, "__stub.Click(MenuBarButton)")
check("and the button works again", ev(lua, "MBB.Drawer.IsOpen()"))
run(lua, "MBB.Drawer.Close()")

# --- Before login ---------------------------------------------------------------
early = client(login=False)
check("the bar is left where it is until login", ev(early, "MicroMenu:GetParent() == MicroMenuContainer and MicroMenuContainer:IsShown()"))
run(early, "MicroMenu:OverrideMicroMenuPosition(UIParent, 'BOTTOMLEFT', UIParent, 'BOTTOMLEFT', 0, 0, true) "
           "__stub.Fire('PLAYER_LOGIN')")
check("logging in in a vehicle leaves the bar to it", ev(early, "MicroMenu:GetParent() == UIParent"))
run(early, "MicroMenu:ResetMicroMenuPosition()")
check("and takes it once the vehicle gives it back", ev(early, "MicroMenu:GetParent() == MenuBarButtonDrawer"))

# --- Edit Mode: the drawer ---------------------------------------------------
run(lua, "MBB.Drawer.Open() EditModeManagerFrame:EnterEditMode()")
check("opening Edit Mode closes the drawer", ev(lua, "not MBB.Drawer.IsOpen() and MicroMenu:GetParent() == MenuBarButtonDrawer"))
run(lua, "MBB.Drawer.Open()")
check("the drawer doesn't open in Edit Mode", ev(lua, "not MBB.Drawer.IsOpen()"))

# --- Edit Mode: selecting ---------------------------------------------------------
check("Edit Mode shows the button's selection box",
      ev(lua, "EM.selection():IsShown() and EM.selection().__look == 'highlight' and not EM.selection():IsSelected()"))
check("its name is the addon's", ev(lua, "EM.selection().system:GetSystemName() == MBB.L.TITLE"))
run(lua, "EM.selection():__Run('OnMouseDown')")
check("clicking it selects it", ev(lua, "EM.selection():IsSelected() and EM.selection().__look == 'selected'"))
check("letting go of whatever the game had selected", ev(lua, "__stub.clearSelected == 1"))
check("and not handing the button to Edit Mode", ev(lua, "EditModeManagerFrame.selected == nil"))
check("and opens its settings", ev(lua, "EM.dialog():IsShown()"))
check("showing its size", ev(lua, "EM.slider().value == 100 and EM.slider().min == 70 and EM.slider().max == 200 "
                                  "and EM.slider().steps == 26"))
check("as a percentage", ev(lua, "EM.slider().formatters[MinimalSliderWithSteppersMixin.Label.Right](150) == '150%'"))
check("beside the button, on the side with more room",
      ev(lua, "select(1, EM.dialog():GetPoint()) == 'RIGHT' and select(2, EM.dialog():GetPoint()) == MenuBarButton"))
run(lua, "EM.selection():__Run('OnMouseDown')")
check("clicking it again doesn't select it twice", ev(lua, "__stub.clearSelected == 1"))
run(lua, "EditModeManagerFrame:SelectSystem(MicroMenuContainer)")
check("selecting one of the game's frames lets go of it",
      ev(lua, "not EM.selection():IsSelected() and EM.selection():IsShown() and not EM.dialog():IsShown()"))
run(lua, "EM.selection():__Run('OnMouseDown') EM.close():__Run('OnClick')")
check("the dialog's close button lets go of it", ev(lua, "not EM.selection():IsSelected() and not EM.dialog():IsShown()"))

# --- Edit Mode: moving -------------------------------------------------------------
run(lua, "EM.selection():__Run('OnDragStart')")
check("dragging selects it and moves the button", ev(lua, "EM.selection():IsSelected() and MenuBarButton.__moving"))
run(lua, "__stub.DragTo(MenuBarButton, 300, 900) EM.selection():__Run('OnDragStop')")
check("dropping it stops moving it", ev(lua, "not MenuBarButton.__moving"))
check("and saves where it is", ev(lua, "select(1, MBB.GetPlacement()) == -660 and select(2, MBB.GetPlacement()) == 360"))
check("anchored by its center again",
      ev(lua, "select(1, MenuBarButton:GetPoint()) == 'CENTER' and select(4, MenuBarButton:GetPoint()) == -660 "
              "and select(5, MenuBarButton:GetPoint()) == 360"))
check("the slider is the button's size", ev(lua, "MBB.L.SIZE == 'Button Size'"))
check("the dialog moves to the side with more room",
      ev(lua, "select(1, EM.dialog():GetPoint()) == 'LEFT'"))

# --- Edit Mode: size ---------------------------------------------------------------
run(lua, "EM.slider():SetValue(150)")
check("the slider sizes the button", ev(lua, "MenuBarButton:GetScale() == 1.5 and select(3, MBB.GetPlacement()) == 1.5"))
check("keeping it where it was",
      ev(lua, "select(1, MBB.GetPlacement()) == -660 and select(2, MBB.GetPlacement()) == 360 "
              "and select(4, MenuBarButton:GetPoint()) == -440 and select(5, MenuBarButton:GetPoint()) == 240"))
check("the menu keeps its usual size", ev(lua, "math.abs(MicroMenu:GetEffectiveScale() - 1) < 1e-9"))
run(lua, "EM.slider():SetValue(104.99)")
check("sizes snap to the slider's steps", ev(lua, "math.abs(MenuBarButton:GetScale() - 1.05) < 1e-9"))
run(lua, "EM.reset():__Run('OnClick')")
check("at every size", ev(lua, "math.abs(MicroMenu:GetEffectiveScale() - 1) < 1e-9"))
check("Reset puts it back in the middle, keeping its size",
      ev(lua, "select(1, MBB.GetPlacement()) == 0 and select(2, MBB.GetPlacement()) == 0 "
              "and math.abs(MenuBarButton:GetScale() - 1.05) < 1e-9 and select(4, MenuBarButton:GetPoint()) == 0"))

run(lua, "EditModeManagerFrame:ExitEditMode()")
check("closing Edit Mode hides the selection and dialog", ev(lua, "not EM.selection():IsShown() and not EM.dialog():IsShown()"))
run(lua, "__stub.Click(MenuBarButton)")
check("and the drawer works again", ev(lua, "MBB.Drawer.IsOpen()"))
run(lua, "MBB.Drawer.Close()")
run(lua, "EditModeManagerFrame:EnterEditMode()")
check("opening Edit Mode again shows it unselected",
      ev(lua, "EM.selection():IsShown() and not EM.selection():IsSelected() and not EM.dialog():IsShown()"))

# --- Edit Mode broken by another addon -------------------------------------------
lua = client()
run(lua, "MBB.Drawer.Open() __stub.brokenSetup = true ok = pcall(EditModeManagerFrame.EnterEditMode, EditModeManagerFrame)")
check("when the game's Edit Mode setup errors (another addon), the button still gets its box",
      ev(lua, "not ok and EM.selection():IsShown() and not MBB.Drawer.IsOpen()"))
run(lua, "EM.selection():__Run('OnMouseDown')")
check("and can be selected", ev(lua, "EM.selection():IsSelected() and EM.dialog():IsShown()"))
run(lua, "EditModeManagerFrame:ExitEditMode()")
check("and the box goes when Edit Mode closes", ev(lua, "not EM.selection():IsShown() and not EM.dialog():IsShown()"))
run(lua, "EditModeManagerFrame:ShowSystemSelections()")
check("shown again when the game shows its boxes again (after a window over Edit Mode)",
      ev(lua, "EM.selection():IsShown() and not EM.selection():IsSelected()"))
run(lua, "EditModeManagerFrame:HideSystemSelections()")
check("and hidden while the game hides them", ev(lua, "not EM.selection():IsShown()"))

# --- Layouts ----------------------------------------------------------------------
lua = client()
run(lua, "__stub.UseLayout('Raid') EditModeManagerFrame:EnterEditMode() "
         "__stub.DragTo(MenuBarButton, 1600, 200) EM.selection():__Run('OnDragStop')")
check("each layout keeps its own place", ev(lua, "MenuBarButtonDB.layouts.Raid.x == 640 and MenuBarButtonDB.layouts.Raid.y == -340"))
run(lua, "__stub.UseLayout('Modern')")
check("switching layout moves the button to that layout's place (the middle, unset)",
      ev(lua, "select(4, MenuBarButton:GetPoint()) == 0 and select(5, MenuBarButton:GetPoint()) == 0"))
run(lua, "EM.selection():__Run('OnMouseDown') EM.slider():SetValue(80)")
check("and size", ev(lua, "MenuBarButtonDB.layouts.Modern.scale == 0.8 and MenuBarButtonDB.layouts.Raid.scale == 1"))
run(lua, "__stub.UseLayout('Raid')")
check("switching back puts it back",
      ev(lua, "select(4, MenuBarButton:GetPoint()) == 640 and MenuBarButton:GetScale() == 1"))
check("the open dialog shows the new layout's size", ev(lua, "EM.dialog():IsShown() and EM.slider().value == 100"))

# --- Saved data -------------------------------------------------------------------
lua = client(after_load="MenuBarButtonDB = { layouts = { Modern = { x = 100, y = -50, scale = 1.25 } } } "
                        "__stub.UseLayout('Modern')")
check("the saved place and size are applied at login",
      ev(lua, "MenuBarButton:GetScale() == 1.25 and select(4, MenuBarButton:GetPoint()) == 80 "
              "and select(5, MenuBarButton:GetPoint()) == -40"))
lua = client(after_load="MenuBarButtonDB = { layouts = { Default = { x = 10, y = 20 } } }")
check("before Edit Mode names a layout, one shared place is used",
      ev(lua, "select(4, MenuBarButton:GetPoint()) == 10 and MenuBarButton:GetScale() == 1"))

# --- Rules --------------------------------------------------------------------------
check("the only globals are the saved data and named frames",
      ADDED_GLOBALS == {"MenuBarButton", "MenuBarButtonDrawer", "MenuBarButtonEditModeDialog", "MenuBarButtonDB"})
lua = client()
source = "\n".join((ADDON / f).read_text() for f in FILES)
keys = list(ev(lua, "MBB.L").keys())
check("every L string is used", all(re.search(r"\bL\.%s\b" % k, source) for k in keys))
used = set(re.findall(r"\bL\.([A-Z_]+)\b", source))
check("every L string used exists", used <= set(keys))
check("the .toc loads only files that are there", all((ADDON / f).is_file() for f in FILES))
check("every Lua file is in the .toc",
      {p.name for p in ADDON.glob("*.lua")} == set(FILES))
check("the version is left to the release", TOC_VERSION == "@project-version@")
check("the version is read from the .toc", ev(lua, "MBB.VERSION") == TOC_VERSION)

failed = [label for label, ok in results if not ok]
print()
print("%d passed, %d failed" % (len(results) - len(failed), len(failed)))
sys.exit(1 if failed else 0)
