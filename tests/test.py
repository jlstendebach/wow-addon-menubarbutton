"""Loads MenuBarButton into a stubbed WoW: Forever client (real Lua 5.1) and
checks it: the drawer, its Edit Mode settings, and the rules every addon
built this way follows (docs/architecture.md, the module rules; the .toc, the README and the
in-game text kept in step with the code).

The stub (wowstub.lua) is modelled on the game's own micro menu and Edit Mode
code (docs/architecture.md, "The game's code we rely on"), but it is not the
client: anything here still needs checking in game.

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
# The files it loads, in order, as paths in the addon folder (the .toc writes
# them the game's way, Core\Core.lua).
FILES = [f.replace("\\", "/") for f in re.findall(r"^([\w\\]+\.lua)\s*$", TOC, re.M)]
TOC_VERSION = re.search(r"^## Version: (.+)$", TOC, re.M).group(1).strip()

results = []


def check(label, cond):
    results.append((label, bool(cond)))
    print(("PASS " if cond else "FAIL ") + label)


ADDED_GLOBALS = set()   # every global the addon's files define as they load


def client(before_load="", after_load="", login=True):
    """A fresh client with MenuBarButton loaded. before_load runs after the
    stub and before the addon, to change what the addon sees at load;
    after_load after it, before login (saved data, which the game loads
    then). login=False stops before PLAYER_LOGIN."""
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute((HERE / "wowstub.lua").read_text())
    lua.execute('__stub.metadata.MenuBarButton = { Version = "%s" }' % TOC_VERSION)
    lua.execute(before_load)
    ns = lua.eval("{}")
    loader = lua.execute("return function(src, name) return assert(loadstring(src, name)) end")
    names = "(function() local t = {} for k in pairs(_G) do t[#t + 1] = tostring(k) end return t end)()"
    before = set(lua.eval(names).values())
    for name in FILES:
        loader((ADDON / name).read_text(), "@" + name)("MenuBarButton", ns)
    ADDED_GLOBALS.update(set(lua.eval(names).values()) - before)
    # The tests' handle on the addon. The game has no such global: the addon
    # keeps its table private (ns).
    lua.globals()["MenuBarButton"] = ns["MenuBarButton"]
    lua.execute('__stub.Fire("ADDON_LOADED", "MenuBarButton")')
    lua.execute(after_load)
    if login:
        lua.execute('__stub.Fire("PLAYER_LOGIN")')
        lua.execute('__stub.Fire("PLAYER_ENTERING_WORLD")')
    return lua


def ev(lua, expr):
    return lua.eval(expr)


def run(lua, code):
    lua.execute(code)


lua = client()

# --- Loading -----------------------------------------------------------------
on_disk = sorted(f.relative_to(ADDON).as_posix() for f in ADDON.rglob("*.lua"))
check("the .toc loads every file in the addon's folders, and only those", on_disk == sorted(FILES))
# The README's file list, one table per folder, has every file under its own.
readme = (ADDON.parent / "README.md").read_text()
listed = {"%s/%s" % (folder, f) for folder, table in re.findall(r"^\*\*`(\w+)/`\*\*[^\n]*\n\n((?:\|[^\n]*\n)+)", readme, re.M)
          for f in re.findall(r"^\| `(\w+\.lua)` \|", table, re.M)}
check("the README lists every file under its folder", listed == set(FILES))
check("version read from the .toc", ev(lua, "MenuBarButton.VERSION") == TOC_VERSION)
check("the .toc keeps the placeholder; releases and deploys stamp the real version", TOC_VERSION == "@project-version@")
check("loads with no errors", ev(lua, "#__stub.errors") == 0)

# --- The button -----------------------------------------------------------------
check("loads, with a button named MenuBarButtonFrame", ev(lua, "MenuBarButtonFrame ~= nil and MenuBarButtonFrame == MenuBarButton.Button.Frame()"))
check("starts in the middle of the screen at full size",
      ev(lua, "select(1, MenuBarButtonFrame:GetPoint()) == 'CENTER' and select(4, MenuBarButtonFrame:GetPoint()) == 0 "
              "and select(5, MenuBarButtonFrame:GetPoint()) == 0 and MenuBarButtonFrame:GetScale() == 1"))
check("the picture is the character's portrait, filling the frame",
      ev(lua, "MenuBarButtonFrame.__textures[1].__portrait == 'player'"))
run(lua, "before = __stub.portraits __stub.Fire('UNIT_PORTRAIT_UPDATE', 'player')")
check("drawn again when the character's look changes", ev(lua, "__stub.portraits == before + 1"))
run(lua, "__stub.Fire('PLAYER_ENTERING_WORLD')")
check("and once the world is loaded", ev(lua, "__stub.portraits == before + 2"))
run(lua, "MenuBarButtonFrame:__Run('OnMouseDown')")
check("pressing dims it", ev(lua, "MenuBarButtonFrame.__textures[1].__dim == 0.7"))
run(lua, "MenuBarButtonFrame:__Run('OnMouseUp')")
check("letting go brings it back", ev(lua, "MenuBarButtonFrame.__textures[1].__dim == 1"))
check("the drawer starts closed", ev(lua, "not MenuBarButton.Button.IsOpen() and not MenuBarButtonDrawerFrame:IsShown()"))
check("Escape knows the drawer", ev(lua, "UISpecialFrames[1] == 'MenuBarButtonDrawerFrame'"))

run(lua, "MenuBarButtonFrame:__Run('OnEnter')")
check("hovering shows a tooltip", ev(lua, "GameTooltip.owner == MenuBarButtonFrame and GameTooltip.lines[1] == MenuBarButton.L.TOOLTIP"
                                         " and GameTooltip.lines[2] == MenuBarButton.L.TOOLTIP_HELP"))

# --- Taking the bar --------------------------------------------------------------
check("at login the drawer takes the game's menu bar", ev(lua, "MicroMenu:GetParent() == MenuBarButtonDrawerFrame"))
check("so the bar's usual place is empty and hidden", ev(lua, "not MicroMenuContainer:IsShown()"))
check("and the bar only shows in the drawer", ev(lua, "MicroMenu:IsShown() and not MicroMenu:IsVisible()"))
check("laid out up to four a row, left to right, growing up",
      ev(lua, "MicroMenu.laidOut.stride == 4 and MicroMenu.laidOut.isHorizontal and MicroMenu.laidOut.right "
              "and MicroMenu.laidOut.up"))
check("its bottom right beside the button's bottom left",
      ev(lua, "select(1, MicroMenu:GetPoint()) == 'BOTTOMRIGHT' and select(2, MicroMenu:GetPoint()) == MenuBarButtonFrame "
              "and select(3, MicroMenu:GetPoint()) == 'BOTTOMLEFT' and select(4, MicroMenu:GetPoint()) < 0 "
              "and select(5, MicroMenu:GetPoint()) == 0"))

# --- Opening ------------------------------------------------------------------
run(lua, "__stub.MouseDown(MenuBarButtonFrame) __stub.Click(MenuBarButtonFrame)")
check("clicking the button opens the drawer", ev(lua, "MenuBarButton.Button.IsOpen() and MicroMenu:IsVisible()"))
check("the bar's usual place stays hidden", ev(lua, "not MicroMenuContainer:IsShown()"))
check("the button stays lit while it's open", ev(lua, "MenuBarButtonFrame.__locked"))
check("listens for clicks elsewhere while open", ev(lua, "__stub.Listening('GLOBAL_MOUSE_DOWN')"))
check("the tooltip goes away on clicking", ev(lua, "not GameTooltip:IsShown()"))

# --- Closing: the button again ------------------------------------------------
run(lua, "__stub.MouseDown(MenuBarButtonFrame) __stub.Click(MenuBarButtonFrame)")
check("clicking the button again closes it", ev(lua, "not MenuBarButton.Button.IsOpen() and not MicroMenu:IsVisible()"))
check("the drawer keeps the bar", ev(lua, "MicroMenu:GetParent() == MenuBarButtonDrawerFrame and not MicroMenuContainer:IsShown()"))
check("the button isn't lit once closed", ev(lua, "not MenuBarButtonFrame.__locked"))
check("and stops listening for clicks", ev(lua, "not __stub.Listening('GLOBAL_MOUSE_DOWN')"))

# --- Closing: choosing a menu button -------------------------------------------
run(lua, "MenuBarButton.Button.Open() __stub.MouseDown(QuestLogMicroButton)")
check("pressing a menu button doesn't close it before its click", ev(lua, "MenuBarButton.Button.IsOpen()"))
run(lua, "__stub.Click(QuestLogMicroButton)")
check("choosing a menu button does what it does", ev(lua, "__stub.opened[#__stub.opened] == 'QuestLogMicroButton'"))
check("and closes the drawer", ev(lua, "not MenuBarButton.Button.IsOpen()"))
check("each menu button is hooked once", ev(lua, "#(CharacterMicroButton.__hooks.OnClick) == 1"))

# --- Closing: anywhere else ------------------------------------------------------
run(lua, "MenuBarButton.Button.Open() __stub.MouseDown(MicroMenu)")
check("clicking inside the drawer (between buttons) keeps it open", ev(lua, "MenuBarButton.Button.IsOpen()"))
run(lua, "__stub.MouseDown(nil)")
check("clicking the game world closes it", ev(lua, "not MenuBarButton.Button.IsOpen()"))
run(lua, "MenuBarButton.Button.Open() __stub.MouseDown(GameTooltip)")
check("clicking another frame closes it", ev(lua, "not MenuBarButton.Button.IsOpen()"))

# --- Closing: Escape, hiding the UI -------------------------------------------
run(lua, "MenuBarButton.Button.Open() __stub.Escape()")
check("Escape closes it", ev(lua, "not MenuBarButton.Button.IsOpen() and not __stub.Listening('GLOBAL_MOUSE_DOWN')"))
run(lua, "MenuBarButton.Button.Open() UIParent:Hide()")
check("hiding the UI (Alt+Z) closes it", ev(lua, "not MenuBarButton.Button.IsOpen() and not __stub.Listening('GLOBAL_MOUSE_DOWN')"))
run(lua, "UIParent:Show()")

# --- Edit Mode settings for the bar --------------------------------------------
run(lua, "MicroMenu.layoutFramesGoingUp = false MicroMenu.isHorizontal = false MenuBarButton.Button.Open()")
check("opening lays the bar out again (Edit Mode sets its orientation on load)",
      ev(lua, "MicroMenu.laidOut.up and MicroMenu.laidOut.isHorizontal and MicroMenu.laidOut.stride == 4"))
run(lua, "MenuBarButton.Button.Close()")

# --- Vehicles and pet battles --------------------------------------------------
run(lua, "MenuBarButton.Button.Open() vehicle = CreateFrame('Frame', nil, UIParent) "
         "MicroMenu:OverrideMicroMenuPosition(vehicle, 'BOTTOMLEFT', vehicle, 'BOTTOMLEFT', 0, 0, true)")
check("a vehicle taking the bar closes the drawer", ev(lua, "not MenuBarButton.Button.IsOpen() and not MenuBarButtonDrawerFrame:IsShown()"))
check("and leaves the bar where the game put it",
      ev(lua, "MicroMenu:GetParent() == vehicle and MicroMenu.isStacked and MicroMenu:IsVisible()"))
run(lua, "__stub.Click(MenuBarButtonFrame)")
check("the button doesn't open an empty drawer meanwhile", ev(lua, "not MenuBarButton.Button.IsOpen() and MicroMenu:GetParent() == vehicle"))
run(lua, "MicroMenu:ResetMicroMenuPosition()")
check("when the game gives the bar back, the drawer takes it again",
      ev(lua, "MicroMenu:GetParent() == MenuBarButtonDrawerFrame and not MicroMenu:IsVisible() "
              "and MicroMenu.laidOut.stride == 4 and MicroMenu.laidOut.up"))
run(lua, "__stub.Click(MenuBarButtonFrame)")
check("and the button works again", ev(lua, "MenuBarButton.Button.IsOpen()"))
run(lua, "MenuBarButton.Button.Close()")

# --- Before login ---------------------------------------------------------------
early = client(login=False)
check("the bar is left where it is until login", ev(early, "MicroMenu:GetParent() == MicroMenuContainer and MicroMenuContainer:IsShown()"))
run(early, "MicroMenu:OverrideMicroMenuPosition(UIParent, 'BOTTOMLEFT', UIParent, 'BOTTOMLEFT', 0, 0, true) "
           "__stub.Fire('PLAYER_LOGIN')")
check("logging in in a vehicle leaves the bar to it", ev(early, "MicroMenu:GetParent() == UIParent"))
run(early, "MicroMenu:ResetMicroMenuPosition()")
check("and takes it once the vehicle gives it back", ev(early, "MicroMenu:GetParent() == MenuBarButtonDrawerFrame"))

# --- Edit Mode: the drawer ---------------------------------------------------
run(lua, "MenuBarButton.Button.Open() EditModeManagerFrame:EnterEditMode()")
check("opening Edit Mode closes the drawer", ev(lua, "not MenuBarButton.Button.IsOpen() and MicroMenu:GetParent() == MenuBarButtonDrawerFrame"))
run(lua, "MenuBarButton.Button.Open()")
check("the drawer doesn't open in Edit Mode", ev(lua, "not MenuBarButton.Button.IsOpen()"))

# --- Edit Mode: selecting ---------------------------------------------------------
check("Edit Mode shows the button's selection box",
      ev(lua, "MenuBarButton.EditMode._test.Selection():IsShown() and MenuBarButton.EditMode._test.Selection().__look == 'highlight' and not MenuBarButton.EditMode._test.Selection():IsSelected()"))
check("its name is the addon's", ev(lua, "MenuBarButton.EditMode._test.Selection().system:GetSystemName() == MenuBarButton.L.TITLE"))
run(lua, "MenuBarButton.EditMode._test.Selection():__Run('OnMouseDown')")
check("clicking it selects it", ev(lua, "MenuBarButton.EditMode._test.Selection():IsSelected() and MenuBarButton.EditMode._test.Selection().__look == 'selected'"))
check("letting go of whatever the game had selected", ev(lua, "__stub.clearSelected == 1"))
check("and not handing the button to Edit Mode", ev(lua, "EditModeManagerFrame.selected == nil"))
check("and opens its settings", ev(lua, "MenuBarButton.EditMode._test.Dialog():IsShown()"))
check("showing its size", ev(lua, "MenuBarButton.EditMode._test.Slider().value == 100 and MenuBarButton.EditMode._test.Slider().min == 70 and MenuBarButton.EditMode._test.Slider().max == 200 "
                                  "and MenuBarButton.EditMode._test.Slider().steps == 26"))
check("as a percentage", ev(lua, "MenuBarButton.EditMode._test.Slider().formatters[MinimalSliderWithSteppersMixin.Label.Right](150) == '150%'"))
check("beside the button, on the side with more room",
      ev(lua, "select(1, MenuBarButton.EditMode._test.Dialog():GetPoint()) == 'RIGHT' and select(2, MenuBarButton.EditMode._test.Dialog():GetPoint()) == MenuBarButtonFrame"))
run(lua, "MenuBarButton.EditMode._test.Selection():__Run('OnMouseDown')")
check("clicking it again doesn't select it twice", ev(lua, "__stub.clearSelected == 1"))
run(lua, "EditModeManagerFrame:SelectSystem(MicroMenuContainer)")
check("selecting one of the game's frames lets go of it",
      ev(lua, "not MenuBarButton.EditMode._test.Selection():IsSelected() and MenuBarButton.EditMode._test.Selection():IsShown() and not MenuBarButton.EditMode._test.Dialog():IsShown()"))
run(lua, "MenuBarButton.EditMode._test.Selection():__Run('OnMouseDown') MenuBarButton.EditMode._test.Close():__Run('OnClick')")
check("the dialog's close button lets go of it", ev(lua, "not MenuBarButton.EditMode._test.Selection():IsSelected() and not MenuBarButton.EditMode._test.Dialog():IsShown()"))

# --- Edit Mode: moving -------------------------------------------------------------
run(lua, "MenuBarButton.EditMode._test.Selection():__Run('OnDragStart')")
check("dragging selects it and moves the button", ev(lua, "MenuBarButton.EditMode._test.Selection():IsSelected() and MenuBarButtonFrame.__moving"))
run(lua, "__stub.DragTo(MenuBarButtonFrame, 300, 900) MenuBarButton.EditMode._test.Selection():__Run('OnDragStop')")
check("dropping it stops moving it", ev(lua, "not MenuBarButtonFrame.__moving"))
check("and saves where it is", ev(lua, "select(1, MenuBarButton.Placement.Get()) == -660 and select(2, MenuBarButton.Placement.Get()) == 360"))
check("anchored by its center again",
      ev(lua, "select(1, MenuBarButtonFrame:GetPoint()) == 'CENTER' and select(4, MenuBarButtonFrame:GetPoint()) == -660 "
              "and select(5, MenuBarButtonFrame:GetPoint()) == 360"))
check("the slider is the button's size", ev(lua, "MenuBarButton.L.SIZE == 'Button Size'"))
check("the dialog moves to the side with more room",
      ev(lua, "select(1, MenuBarButton.EditMode._test.Dialog():GetPoint()) == 'LEFT'"))

# --- Edit Mode: size ---------------------------------------------------------------
run(lua, "MenuBarButton.EditMode._test.Slider():SetValue(150)")
check("the slider sizes the button", ev(lua, "MenuBarButtonFrame:GetScale() == 1.5 and select(3, MenuBarButton.Placement.Get()) == 1.5"))
check("keeping it where it was",
      ev(lua, "select(1, MenuBarButton.Placement.Get()) == -660 and select(2, MenuBarButton.Placement.Get()) == 360 "
              "and select(4, MenuBarButtonFrame:GetPoint()) == -440 and select(5, MenuBarButtonFrame:GetPoint()) == 240"))
check("the menu keeps its usual size", ev(lua, "math.abs(MicroMenu:GetEffectiveScale() - 1) < 1e-9"))
run(lua, "MenuBarButton.EditMode._test.Slider():SetValue(104.99)")
check("sizes snap to the slider's steps", ev(lua, "math.abs(MenuBarButtonFrame:GetScale() - 1.05) < 1e-9"))
run(lua, "MenuBarButton.EditMode._test.Reset():__Run('OnClick')")
check("at every size", ev(lua, "math.abs(MicroMenu:GetEffectiveScale() - 1) < 1e-9"))
check("Reset puts it back in the middle, keeping its size",
      ev(lua, "select(1, MenuBarButton.Placement.Get()) == 0 and select(2, MenuBarButton.Placement.Get()) == 0 "
              "and math.abs(MenuBarButtonFrame:GetScale() - 1.05) < 1e-9 and select(4, MenuBarButtonFrame:GetPoint()) == 0"))

run(lua, "EditModeManagerFrame:ExitEditMode()")
check("closing Edit Mode hides the selection and dialog", ev(lua, "not MenuBarButton.EditMode._test.Selection():IsShown() and not MenuBarButton.EditMode._test.Dialog():IsShown()"))
run(lua, "__stub.Click(MenuBarButtonFrame)")
check("and the drawer works again", ev(lua, "MenuBarButton.Button.IsOpen()"))
run(lua, "MenuBarButton.Button.Close()")
run(lua, "EditModeManagerFrame:EnterEditMode()")
check("opening Edit Mode again shows it unselected",
      ev(lua, "MenuBarButton.EditMode._test.Selection():IsShown() and not MenuBarButton.EditMode._test.Selection():IsSelected() and not MenuBarButton.EditMode._test.Dialog():IsShown()"))

# --- Edit Mode broken by another addon -------------------------------------------
lua = client()
run(lua, "MenuBarButton.Button.Open() __stub.brokenSetup = true ok = pcall(EditModeManagerFrame.EnterEditMode, EditModeManagerFrame)")
check("when the game's Edit Mode setup errors (another addon), the button still gets its box",
      ev(lua, "not ok and MenuBarButton.EditMode._test.Selection():IsShown() and not MenuBarButton.Button.IsOpen()"))
run(lua, "MenuBarButton.EditMode._test.Selection():__Run('OnMouseDown')")
check("and can be selected", ev(lua, "MenuBarButton.EditMode._test.Selection():IsSelected() and MenuBarButton.EditMode._test.Dialog():IsShown()"))
run(lua, "EditModeManagerFrame:ExitEditMode()")
check("and the box goes when Edit Mode closes", ev(lua, "not MenuBarButton.EditMode._test.Selection():IsShown() and not MenuBarButton.EditMode._test.Dialog():IsShown()"))
run(lua, "EditModeManagerFrame:ShowSystemSelections()")
check("shown again when the game shows its boxes again (after a window over Edit Mode)",
      ev(lua, "MenuBarButton.EditMode._test.Selection():IsShown() and not MenuBarButton.EditMode._test.Selection():IsSelected()"))
run(lua, "EditModeManagerFrame:HideSystemSelections()")
check("and hidden while the game hides them", ev(lua, "not MenuBarButton.EditMode._test.Selection():IsShown()"))

# --- Layouts ----------------------------------------------------------------------
lua = client()
run(lua, "__stub.UseLayout('Raid') EditModeManagerFrame:EnterEditMode() "
         "__stub.DragTo(MenuBarButtonFrame, 1600, 200) MenuBarButton.EditMode._test.Selection():__Run('OnDragStop')")
check("each layout keeps its own place", ev(lua, "MenuBarButtonDB.layouts.Raid.x == 640 and MenuBarButtonDB.layouts.Raid.y == -340"))
run(lua, "__stub.UseLayout('Modern')")
check("switching layout moves the button to that layout's place (the middle, unset)",
      ev(lua, "select(4, MenuBarButtonFrame:GetPoint()) == 0 and select(5, MenuBarButtonFrame:GetPoint()) == 0"))
run(lua, "MenuBarButton.EditMode._test.Selection():__Run('OnMouseDown') MenuBarButton.EditMode._test.Slider():SetValue(80)")
check("and size", ev(lua, "MenuBarButtonDB.layouts.Modern.scale == 0.8 and MenuBarButtonDB.layouts.Raid.scale == 1"))
run(lua, "__stub.UseLayout('Raid')")
check("switching back puts it back",
      ev(lua, "select(4, MenuBarButtonFrame:GetPoint()) == 640 and MenuBarButtonFrame:GetScale() == 1"))
check("the open dialog shows the new layout's size", ev(lua, "MenuBarButton.EditMode._test.Dialog():IsShown() and MenuBarButton.EditMode._test.Slider().value == 100"))

# --- Saved data -------------------------------------------------------------------
lua = client(after_load="MenuBarButtonDB = { layouts = { Modern = { x = 100, y = -50, scale = 1.25 } } } "
                        "__stub.UseLayout('Modern')")
check("the saved place and size are applied at login",
      ev(lua, "MenuBarButtonFrame:GetScale() == 1.25 and select(4, MenuBarButtonFrame:GetPoint()) == 80 "
              "and select(5, MenuBarButtonFrame:GetPoint()) == -40"))
lua = client(after_load="MenuBarButtonDB = { layouts = { Default = { x = 10, y = 20 } } }")
check("before Edit Mode names a layout, one shared place is used",
      ev(lua, "select(4, MenuBarButtonFrame:GetPoint()) == 10 and MenuBarButtonFrame:GetScale() == 1"))


# =============================================================================
# The rules (docs/architecture.md). Keep these at the end of the file.
# =============================================================================

# --- Modules -------------------------------------------------------------------
# Every call one file makes into another module is checked against the rules:
# calls go down the layers, across between features only along the allowed
# links, never up; and only to names on the target module's list of public
# APIs, read from the architecture document. A file's module is its folder;
# a folder that's added needs its module here (and in the architecture
# document).
MODULE_FOLDER = {"Core": "Core", "Button": "Button", "EditMode": "EditMode"}
MODULE_OF = {name: MODULE_FOLDER[name.split("/")[0]] for name in FILES
             if "/" in name and name.split("/")[0] in MODULE_FOLDER}
LAYER = {"Core": 0, "Button": 1, "EditMode": 1}
# Feature to feature (the architecture document's rule 2), as ("From", "To").
ALLOWED_ACROSS = {("EditMode", "Button")}
ARCHITECTURE = (ADDON.parent / "docs" / "architecture.md").read_text()


def public_apis():
    """{ module: { "Table.name" or "Table.*" } }, from the document's list."""
    section = ARCHITECTURE.split("## Public APIs", 1)[1].split("\n## ", 1)[0]
    apis = {}
    for module, names in re.findall(r"^- \*\*(.+?)\*\*: (.+)$", section, re.M):
        apis[module] = set(re.findall(r"`([\w.*]+)`", names))
    return apis


def module_tables():
    """{ table: file } for every module table (MenuBarButton.X = X)."""
    owner = {}
    for name in FILES:
        for table in re.findall(r"^MenuBarButton\.([A-Z]\w*)\s*=\s*\1\s*$", (ADDON / name).read_text(), re.M):
            owner.setdefault(table, name)
    return owner


def module_calls():
    """{ (from file, to file, "Table.name") }: every use a file makes of another
    file's module table, directly (MenuBarButton.X.f) or through a local alias."""
    owner = module_tables()
    calls = set()
    for name in FILES:
        code = re.sub(r"--[^\n]*", "", (ADDON / name).read_text())
        uses = re.findall(r"MenuBarButton\.([A-Z]\w+)[.:](\w+)", code)
        for alias, table in re.findall(r"local\s+(\w+)\s*=\s*MenuBarButton\.([A-Z]\w+)\b(?![.:])", code):
            uses += [(table, field) for field in re.findall(r"(?<![\w.])" + alias + r"[.:](\w+)", code)]
        for table, field in uses:
            if table in owner and owner[table] != name:
                calls.add((name, owner[table], table + "." + field))
    return calls


def breaks_rules(source, target, used, apis):
    a, b = MODULE_OF[source], MODULE_OF[target]
    if a == b:
        return None
    if LAYER[b] > LAYER[a]:
        return "upward"
    if LAYER[b] == LAYER[a] and (a, b) not in ALLOWED_ACROSS:
        return "across without an allowed link"
    api = apis.get(b, set())
    if used not in api and used.split(".")[0] + ".*" not in api:
        return "not in %s's public API" % b
    return None


unplaced = [name for name in FILES if name not in MODULE_OF]
check("every file is in a module's folder" + (" (not placed: %s)" % ", ".join(unplaced) if unplaced else ""), not unplaced)
apis = public_apis()
check("the architecture document lists every module's public API", set(apis) == set(LAYER))
if not unplaced:
    broken = sorted("%s>%s (%s: %s)" % (source, used, target, why) for source, target, used in module_calls()
                    for why in [breaks_rules(source, target, used, apis)] if why)
    check("no calls that break the module rules" + (" (%s)" % "; ".join(broken) if broken else ""), not broken)
    # Every name on the list is one its module defines.
    owner = module_tables()
    sources = {module: "".join((ADDON / f).read_text() for f in FILES if MODULE_OF[f] == module) for module in LAYER}

    def defines(module, name):
        return re.search(r"(?:function\s+%s\s*\(|^%s\s*=)" % (re.escape(name), re.escape(name)), sources[module], re.M)
    stale = sorted(name for module, names in apis.items() for name in names
                   if name.startswith("MenuBarButton.") and not (module == "Core" and defines(module, name))
                   or not name.endswith(".*") and not name.startswith("MenuBarButton.")
                   and not (name.split(".")[0] in owner and MODULE_OF[owner[name.split(".")[0]]] == module
                            and defines(module, name)))
    check("every name on the public API lists is defined by its module" + (" (%s)" % ", ".join(stale) if stale else ""),
          not stale)
    # The addon's own table (MenuBarButton.X that isn't a module table) is Core's:
    # only Core puts things there, and another module uses only what Core's
    # list names, as MenuBarButton.X.
    root = {}
    for name in FILES:
        code = re.sub(r"--[^\n]*", "", (ADDON / name).read_text())
        for field in re.findall(r"^function\s+MenuBarButton\.(\w+)\s*\(", code, re.M) + re.findall(r"^MenuBarButton\.(\w+)\s*=", code, re.M):
            if field not in owner:
                root.setdefault(field, set()).add(name)
    outside = sorted("%s (%s)" % (field, ", ".join(sorted(files))) for field, files in root.items()
                     if any(MODULE_OF[f] != "Core" for f in files))
    check("only Core puts things on the addon's own table" + (" (%s)" % "; ".join(outside) if outside else ""), not outside)
    unlisted = sorted({"%s>MenuBarButton.%s" % (name, field) for name in FILES if MODULE_OF[name] != "Core"
                       for field in re.findall(r"MenuBarButton\.(\w+)", re.sub(r"--[^\n]*", "", (ADDON / name).read_text()))
                       if field in root and "MenuBarButton." + field not in apis["Core"]})
    check("other modules use only the names Core lists on the addon's own table"
          + (" (%s)" % "; ".join(unlisted) if unlisted else ""), not unlisted)

# --- Globals ---------------------------------------------------------------------
# No global addon table: it's private (ns). Its globals are only what the game
# needs by name: saved variables, the slash command, named frames.
check("the addon defines no global MenuBarButton", "MenuBarButton" not in ADDED_GLOBALS)
stray = sorted(g for g in ADDED_GLOBALS if g not in ("MenuBarButtonDB", "MenuBarButtonCharDB")
               and not re.match(r"^SLASH_MENUBARBUTTON\d$", g) and not re.match(r"^MenuBarButton\w*(Button|Frame|Panel)$", g))
check("its only globals are saved variables, the slash command and named frames" + (" (%s)" % ", ".join(stray) if stray else ""),
      not stray)

# --- Test-only helpers -------------------------------------------------------------
# They live under Module._test: the addon itself never reaches them, and none
# is left behind that no test uses.
helpers, misuse = set(), []
for name in FILES:
    code = re.sub(r"--[^\n]*", "", (ADDON / name).read_text())
    helpers |= set(re.findall(r"^function\s+(\w+\._test\.\w+)\s*\(", code, re.M))
    rest = re.sub(r"^\w+\._test = \{\}$|^function\s+\w+\._test\.\w+\s*\(", "", code, flags=re.M)
    misuse += ["%s:%d" % (name, rest.count("\n", 0, m.start()) + 1) for m in re.finditer(r"\b_test\b", rest)]
check("the addon never uses its test-only helpers" + (" (%s)" % ", ".join(misuse) if misuse else ""), not misuse)
tests = pathlib.Path(__file__).read_text()
unused = sorted(h for h in helpers if not re.search(r"\b%s\._test\.%s\b" % (re.escape(h.split(".")[0]), h.split(".")[2]), tests))
check("every test-only helper is used by a test" + (" (unused: %s)" % ", ".join(unused) if unused else ""), not unused)

# --- In-game text ------------------------------------------------------------------------
# Every string in L is used somewhere.
sources = "".join((ADDON / name).read_text() for name in FILES)
keys = re.findall(r"^    ([A-Z][A-Z0-9_]+) = ", (ADDON / "Core" / "Core.lua").read_text(), re.M)
unused = [k for k in keys if not re.search(r"L\.%s\b" % k, sources)]
check("every string in L is used" + (" (unused: %s)" % ", ".join(unused) if unused else ""), not unused)
missing = sorted(set(re.findall(r"\bL\.([A-Z][A-Z0-9_]+)\b", sources)) - set(keys))
check("every string used is in L" + (" (missing: %s)" % ", ".join(missing) if missing else ""), not missing)


print()
failed = [label for label, ok in results if not ok]
print("%d passed, %d failed" % (len(results) - len(failed), len(failed)))
sys.exit(1 if failed else 0)
