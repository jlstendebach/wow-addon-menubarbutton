# Decisions

Why the addon works the way it does: the choices made while building it, what
was tried and dropped, and what's still open. `README.md` says what it does;
this says why. Read it before changing something, so a rejected idea isn't
tried again by accident.

## The drawer

- **Borrow the game's menu bar, not copies of its buttons** (2026-11-30).
  Copies would lose the alert glows (the cyan diamonds), the "new talent
  points" and similar help tips, and keybinds in tooltips, and every client
  change to the buttons would need copying. The game moves the bar itself for
  vehicles and pet battles (`MicroMenu:OverrideMicroMenuPosition`), and its
  layout code skips anchoring the bar to its container while it's parented
  elsewhere, so borrowing works with the game rather than around it.
- **The whole bar, laid out by the game**: the drawer sets the bar's grid
  settings (four a row, left to right, growing up) and calls its own
  `Layout`, rather than placing each button. The game re-lays the bar out
  whenever buttons change (`UpdateMicroButtons`); placing buttons by hand
  would be undone then. The bar's border art comes along and frames the
  drawer.
- **Its look, from Josh's mockup**: to the left of the button, bottom edges
  lined up, growing up, up to four a row. Last row's gap is on the right
  (the game's grid fills rows from the left).
- **Given back as it was**: the four grid settings are saved before and
  restored after, then the container lays it out and anchors it again. If
  the bar itself was hidden, it's shown in the drawer and hidden again.
- **The regular bar is left alone** (Josh's call): he hides it himself.
  While the drawer is open the regular bar is empty, since its buttons are in
  the drawer; with it hidden, that never shows.
- **Not while the game has the bar** (a vehicle's bar, a pet battle) or in
  Edit Mode: the click does nothing. If the game takes it while the drawer
  is open, the drawer closes and leaves it to the game, which puts it back
  with Edit Mode's settings (`ResetMicroMenuPosition`).
- **Closing**: the button again; choosing a button (hooked after the button's
  own click, so it opens its window first); any other click
  (`GLOBAL_MOUSE_DOWN`, which fires for the game world too, listened for only
  while open; clicks on the button or inside the drawer are left to their
  own clicks); Escape (`UISpecialFrames`); Edit Mode opening; anything that
  hides the drawer (Alt+Z), through its OnHide.
- **The drawer is the button's child**, so sizing the button sizes the
  drawer: one size to set.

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
- **Size** 70% to 200% in 5% steps, the menu bar's own Edit Mode range.
- **Starts in the middle of the screen** (Josh's call, for now).

## Releases and workflow

Copied from Vendor Profit: versions from commit messages on merge to `main`,
`deploy.bat` with styled output and version stamping, `update.bat`.

## Open items

- **Unconfirmed in game**: everything; first written 2026-11-30 against the
  game's published UI code and a stub. In particular: that the borrowed bar
  lays out and gives back cleanly (and the regular bar looks right after),
  the gap between button and drawer, that the selection box, dialog and
  slider look right built outside Edit Mode, that layout switches move the
  button, and that nothing reports blocked actions (taint) after using the
  drawer, especially entering a vehicle in combat.
- **The icon** (2026-11-30): a cog (`INV_Misc_Gear_01`) in the action
  button border, replacing the backpack placeholder. The game's own menu bar
  art was passed over: each piece is one of the drawer's buttons, so it
  would look like a copy of that one. To check in game.
