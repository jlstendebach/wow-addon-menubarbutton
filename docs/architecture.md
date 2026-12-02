# Architecture

How Menu Bar Button is split into modules, what each owns, and how they may
call each other. The tests read this document (the public API list) and
check the code against it, so keep it in step. The method is the playbook's
(wow-addon-development/playbook.md, "Architecture").

## Layers

```
 Features      Button  <----  EditMode
                  |              |
 Foundation    Core
```

- **Features** are what a player sees and does: the button and its drawer
  (Button), and the button's Edit Mode settings (EditMode).
- **Foundation**: Core (the in-game text and the version). No shared layer
  and no UI kit: the addon has no window.

## The rules

1. **Calls go down.** A module may call the public API of any module in a
   lower layer. Nothing calls up.
2. **Across only through an API, never in a circle.** One feature may call
   another feature's public API only along a link listed here. Allowed
   today:
   - EditMode → Button (the button's frame and placement, and closing the
     drawer when Edit Mode opens)
3. **News goes up as events.** What a lower layer, or a feature with no
   link, needs to hear about is an event on a bus. There's none yet (see
   Events).
4. **Data has one owner.** Each module owns its saved data (Modules,
   below). No other module reads or writes it.
5. **Sealed internals.** A module keeps its insides as file-local `local`s
   and exports its API tables. Module tables live in the addon's private
   namespace (`ns`), never in a global.
6. **Pages belong to their feature.** (No window, so no pages yet.)
7. **Tests belong to the module they test.** Helpers only tests use go
   under `Module._test`, which the addon never uses. Tests touch saved data
   directly only to seed an older save or check what's saved.
8. **The rules are tested.** `tests/test.py` checks every call between
   modules against the layers, the allowed links and the public API list
   below; that every listed name exists; and that only Core puts names on
   the addon's own table.

## Modules

| Module | Folder and files | Owns saved data | Listens to |
|---|---|---|---|
| **Core** | `Core/`: Core | none | none |
| **Button** | `Button/`: Placement, Button | `MenuBarButtonDB.layouts` (account) | game: `PLAYER_LOGIN`, `GLOBAL_MOUSE_DOWN` (while open), portrait events |
| **EditMode** | `EditMode/`: EditMode | none | game: `PLAYER_LOGIN` |

## Public APIs

What each module offers the others: the only names another module may use.
`Table.*` means every field of a table of data; `MenuBarButton.X` is a name on
the addon's own table, which only Core fills.

- **Core**: `MenuBarButton.L`
- **Button**: `Button.Frame`, `Button.Close`, `Button.ApplyPlacement`, `Button.SavePlacement`, `Placement.Get`, `Placement.Reset`, `Placement.MIN_SCALE`, `Placement.MAX_SCALE`, `Placement.SCALE_STEP`
- **EditMode**: none (nothing calls it)

## Events

None: no module has news another needs. The template's events bus
(`Core/Events.lua`) comes back, with its tests, the first time one does.

| Event | Sent by | Arguments | When |
|---|---|---|---|

## The game's code we rely on

From Forever's published interface code (github.com/Gethe/wow-ui-source,
branch `forever`, build 1.60.1 (71139)). After a game patch, check these
still hold.

**The menu bar** (`Blizzard_MicroMenu`):

- `MicroMenu` is a grid layout frame: its `stride`, `isHorizontal`,
  `layoutFramesGoingRight` and `layoutFramesGoingUp` fields set the grid,
  and `MicroMenu:Layout()` lays it out (its buttons carry `layoutIndex`).
- `MicroMenuMixin:Layout` anchors the bar to `MicroMenuContainer` only
  while the bar is parented to it, and `MicroMenuContainer:Layout` returns
  early otherwise: so the bar can be held elsewhere.
- The game moves the bar itself: `MicroMenu:OverrideMicroMenuPosition`
  (vehicles' bar, pet battles) and `MicroMenu:ResetMicroMenuPosition`
  (back to the container, also run by `MainActionBarMixin:OnShow`), which
  reapplies the Edit Mode settings. Button hooks both.
- Edit Mode's menu bar settings (orientation, order) write those grid
  fields whenever a layout loads, so Button sets them again on every open.

**Edit Mode** (`Blizzard_EditMode`):

- `EditModeManagerFrame:IsEditModeActive()`.
- `ShowSystemSelections` / `HideSystemSelections`: the first step of
  entering and leaving Edit Mode, and also run while a window is open over
  it. Hooked rather than the `EditMode.Enter` / `EditMode.Exit` events,
  which come last and are skipped if the game's setup errors.
- `SelectSystem` (hooked: selecting a game frame deselects the button) and
  `ClearSelectedSystem` (called: written to be safe to call from addons).
- `UpdateLayoutInfo` (hooked: a layout loaded or switched) and
  `GetActiveLayoutInfo().layoutName`.
- Templates: `EditModeSystemSelectionTemplate` (`ShowHighlighted`,
  `ShowSelected`, `IsSelected`, and `self.system:GetSystemName()` for its
  label), `DialogBorderTranslucentTemplate`,
  `MinimalSliderWithSteppersTemplate` (`Init`, `RegisterCallback`,
  `MinimalSliderWithSteppersMixin.Event.OnValueChanged`, `.Label.Right`,
  `CreateMinimalSliderFormatter`), `UIPanelCloseButton`,
  `UIPanelButtonTemplate`; the string `HUD_EDIT_MODE_RESET_POSITION`.

**Elsewhere**: `GLOBAL_MOUSE_DOWN` (fires for any click, the game world
included), `UISpecialFrames` (Escape), `SetPortraitTexture` with
`UNIT_PORTRAIT_UPDATE` and `PORTRAITS_UPDATED`.

## Choices made along the way

Defaults chosen while planning, recorded so they can be changed on purpose.

- **Brought in line with the playbook** (2026-12-02): the three files became
  one folder per module; the frames were renamed so none has the addon's
  own name (`MenuBarButton` was the button's frame; now
  `MenuBarButtonFrame`, `MenuBarButtonDrawerFrame`,
  `MenuBarButtonEditModePanel`); the placement functions moved off the
  addon's own table into `Placement` (Button's); no events bus and no slash
  command until something needs them.
- **EditMode is a feature beside Button**, with a link to it, rather than a
  layer above: it's the button's settings, the way a page belongs to its
  feature.
