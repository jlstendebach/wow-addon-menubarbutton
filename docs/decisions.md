# Decisions

Why the addon works the way it does: the choices made while building it, what
was tried and dropped, and what's still open. `README.md` says what it does;
this says why. Read it before changing something, so a rejected idea isn't
tried again by accident.

## The drawer

- **The game's own menu bar, not copies of its buttons** (2026-11-30).
  Copies would lose the alert glows (the cyan diamonds), the "new talent
  points" and similar help tips, and keybinds in tooltips, and every client
  change to the buttons would need copying. The game moves the bar itself for
  vehicles and pet battles (`MicroMenu:OverrideMicroMenuPosition`), and its
  layout code skips anchoring the bar to its container while it's parented
  elsewhere, so holding it works with the game rather than around it.
- **The whole bar, laid out by the game**: the drawer sets the bar's grid
  settings (four a row, left to right, growing up) and calls its own
  `Layout`, rather than placing each button. The game re-lays the bar out
  whenever buttons change (`UpdateMicroButtons`); placing buttons by hand
  would be undone then. The bar's border art comes along and frames the
  drawer.
- **Its look, from Josh's mockup**: to the left of the button, bottom edges
  lined up, growing up, up to four a row. Last row's gap is on the right
  (the game's grid fills rows from the left).
- **The drawer keeps the bar; the regular bar is hidden** (2026-11-30,
  Josh's call). First version borrowed the bar only while the drawer was
  open and gave it back after (laid out as before), leaving the regular bar
  for Josh to hide himself. In game, the regular bar emptied and refilled
  with every click. Now the drawer takes the bar at login and keeps it, and
  hides its usual place (`MicroMenuContainer`, which also takes its Edit
  Mode box away). Opening and closing only show and hide the drawer. No
  setting to keep the regular bar: turning the addon off brings it back,
  since nothing is saved.
- **Laid out on every open**: Edit Mode sets the bar's orientation and order
  again whenever it loads its menu bar settings, so the grid is set again
  each time the drawer opens.
- **Vehicles and pet battles**: the game takes the bar
  (`OverrideMicroMenuPosition`); the drawer closes and doesn't open
  meanwhile. When the game gives it back (`ResetMicroMenuPosition`, also
  run whenever the main action bar shows), the drawer takes it again. At
  login in a vehicle, it waits for that.
- **Closing**: the button again; choosing a button (hooked after the button's
  own click, so it opens its window first); any other click
  (`GLOBAL_MOUSE_DOWN`, which fires for the game world too, listened for only
  while open; clicks on the button or inside the drawer are left to their
  own clicks); Escape (`UISpecialFrames`); Edit Mode opening; anything that
  hides the drawer (Alt+Z), through its OnHide.
- **The drawer is the button's child** so it moves with it, but it's scaled
  back by the button's size (2026-11-30, Josh's call): sizing the button
  leaves the menu its usual size. It used to grow with the button, and the
  slider was labelled with the game's menu bar size text.

## Edit Mode

- **Our own, beside Edit Mode** (2026-11-30). The game has no way for addons
  to add frames to Edit Mode. LibEditMode does it, but Josh wanted no other
  addons, and it's someone else's code to keep up with. So the button gets
  the game's own selection template, dialog border and slider, with its own
  clicks and drags (the template's own would hand the button to Edit Mode,
  which doesn't know it).
- **One selection at a time**: selecting the button calls
  `EditModeManagerFrame:ClearSelectedSystem()`, which the game makes safe to
  call from addons (it delegates when called insecurely); selecting a game
  frame lets go of the button (`hooksecurefunc` on `SelectSystem`).
- **Per layout**, by layout name, saved for the account, as the game's own
  frames are. Applied when Edit Mode loads or switches a layout (hooked on
  `UpdateLayoutInfo`).
- **Shown with the game's own selection boxes** (2026-11-30): hooked on
  `ShowSystemSelections` / `HideSystemSelections`, not the `EditMode.Enter`
  / `EditMode.Exit` events. The game sends Enter last, after setting up its
  other Edit Mode frames; in game, Edit Mode Plus had moved Status Bar 2
  into its hider frame, Blizzard's setup errored on it, Enter never came and
  the button got no box. Showing the boxes is the game's first step, and it
  also hides and shows them while a window is open over Edit Mode.
- **Saved as made**: Edit Mode's Save and Revert, and its snapping, don't
  cover the button.
- **Button Size**, 70% to 200% in 5% steps (the menu bar's own Edit Mode
  range): the button only, not the menu.
- **Starts in the middle of the screen** (Josh's call, for now).

## Releases and workflow

The playbook's (`wow-addon-development`, `template/`; first copied from Vendor
Profit before the playbook had its own repository): versions from commit
messages on merge to `main`,
`deploy.bat` with styled output and version stamping, `update.bat`.

- **Brought in line with the playbook** (2026-12-02, Josh's call): module
  folders (Core, Button, EditMode), `docs/architecture.md` with the game's
  code we rely on, the template's test harness and rule checks, the
  template's `CLAUDE.md`. Frames renamed so none carries the addon's own
  name (a global `MenuBarButton` looked like the addon table the rules
  forbid). No events bus or slash command: nothing needs them yet.
  Later that day, after the playbook said to merge rather than replace:
  the test stub is the template's, with this addon's pieces after it
  (children, scale, anchors, hooks, the mouse, the micro menu and Edit
  Mode), and the deploy flag named after the addon (`MENUBARBUTTON_UPDATING`).

## Open items

- **Unconfirmed in game**: written 2026-11-30 against the game's published
  UI code and a stub. Seen: the drawer opening, the Edit Mode box (after the
  fix above). Not yet: that the bar stays in the drawer through vehicles,
  pet battles and Edit Mode layout changes, the gap between button and
  drawer, that the selection box, dialog and
  slider look right built outside Edit Mode, that layout switches move the
  button, and that nothing reports blocked actions (taint) after using the
  drawer, especially entering a vehicle in combat.
- **The icon** (2026-11-30): your character's portrait, as on the menu
  bar's Character button, in the action button border (Josh's pick),
  centered and zoomed out (first cropped tight around the face; Josh: zoom
  out and center), on a dark slot for the round portrait's corners. It
  appears twice while the drawer is open (the drawer's Character button is
  at the far end of its bottom row). Tried before it: the backpack
  placeholder; a cog (the picture wasn't right, the border was); the menu
  bar in miniature, four of its buttons 2 by 2 (didn't look great). The cog
  beat a scroll, book, bag and letter. The addon list's icon is the cog.
