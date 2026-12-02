# Menu Bar Button

A World of Warcraft: Forever addon: one button that opens the game's menu bar (Character, Professions, Spellbook, ... Help) beside it like a drawer.

- **Click the button** to open the drawer: the menu bar's buttons, up to four a row, to the left of the button, growing up from its bottom edge.
- **It closes** when you click the button again, choose one of its buttons, click anywhere else, press Escape, or open Edit Mode.
- **Move and size it in Edit Mode.** It shows the usual selection box: drag it to move it, click it for its settings (the button's size, and reset to the middle of the screen; the menu keeps its usual size). Each Edit Mode layout keeps its own place and size.

The drawer replaces the regular menu bar at the bottom right: its buttons are only in the drawer. Turn the addon off to have the regular bar back; nothing about it is saved.

## Install

Download the latest `MenuBarButton-<version>.zip` from the repository's **Releases** and unzip it into `World of Warcraft\_forever_\Interface\AddOns\`, or copy the `MenuBarButton` folder there yourself. Everything in it is the addon; everything outside it is for development.

```
wow-addon-menubarbutton/
    MenuBarButton/    <- the addon; copy this folder as-is
    tests/            <- stubbed-client tests
    scripts/          <- release versioning and version stamping
    docs/             <- architecture and decisions
    .github/          <- the test and release workflows
    deploy.bat        <- copies the addon into WoW (development)
    update.bat        <- brings your branch up to date with main, then deploys
    README.md
```

The folder must stay named `MenuBarButton` to match `MenuBarButton.toc`.

For development on Windows, `deploy.bat` mirrors the folder into AddOns and stamps the version from git, showing the commit it deployed (and *+ uncommitted changes* when there are edits not committed yet). Run it, then `/reload` in game, or restart WoW if files were added or removed. It expects WoW in `C:\Program Files (x86)\World of Warcraft`; if yours is elsewhere, create a `deploy.local.bat` next to it (git ignores it) with one line:

```bat
set "ADDONS=D:\Games\World of Warcraft\_forever_\Interface\AddOns"
```

`update.bat` brings the branch you're on up to date with `main`, fetches the release tags, and runs `deploy.bat`.

## How it works

Files, one folder per module (`docs/architecture.md`), in `MenuBarButton/`:

**`Core/`**: what every part of the addon shares.

| File | What it does |
| --- | --- |
| `Core.lua` | The in-game text and the version |

**`Button/`**: the button and its drawer.

| File | What it does |
| --- | --- |
| `Placement.lua` | Where the button is and how big, saved for each Edit Mode layout |
| `Button.lua` | The button (its portrait picture, tooltip, click) and the drawer that holds the menu bar |

**`EditMode/`**: the button's Edit Mode settings.

| File | What it does |
| --- | --- |
| `EditMode.lua` | The button's Edit Mode selection box and settings dialog (Button Size, Reset To Default Position) |

Saved data (`MenuBarButtonDB`, for the account): `layouts`, the button's place and size for each Edit Mode layout by name: `x` and `y` (its center's offset from the screen's center) and `scale`. Nothing about the menu bar is saved.

**The drawer** holds the game's own menu bar (`MicroMenu`) instead of copies of its buttons, so they keep their alert glows, tooltips, keybinds and what they open. At login it takes the bar from its usual place, hides that place (the bar's Edit Mode container), and lays the bar out as a grid up to four wide, filled left to right from the bottom row up; opening and closing just shows and hides the drawer. The game itself moves the bar the same way for vehicles and pet battles: the drawer closes when it does, doesn't open while the game has the bar, and takes it back when the game returns it. A click anywhere is noticed with the game's `GLOBAL_MOUSE_DOWN` event, only listened for while the drawer is open; Escape closes it through `UISpecialFrames`.

**Edit Mode** doesn't let addons add their frames, so the button's Edit Mode is built beside it from the game's own pieces: its selection box template, its dialog border and its slider. Selecting the button lets go of whatever Edit Mode had selected, and selecting one of the game's frames lets go of the button. Edit Mode's snapping, Save and Revert don't apply to the button: changes are saved as they're made.

## Tests

`tests/` loads the addon into a stubbed WoW client, modelled on the game's micro menu and Edit Mode code, running real Lua 5.1:

```powershell
pip install lupa
python tests/test.py
```

The stub is not the real client. Anything it passes still needs checking in game.

## Contributing

`CLAUDE.md` holds the project's rules and the routine for every change, for Claude sessions and people alike. Personal additions go in a `CLAUDE.local.md`, which git ignores.

Every pull request into `main` is checked by `.github/workflows/test.yml`: the tests pass, every commit is a [Conventional Commit](https://www.conventionalcommits.org/) (`feat: ...`, `fix: ...`), the `.toc` still says `## Version: @project-version@`, and it notes what merging would release.

## Releases

Releases are automatic, and nobody sets the version by hand. Merging into `main` runs `.github/workflows/release.yml`, which, if anything in `MenuBarButton/` changed since the last release:

1. works out the version (`scripts/next-version.sh`) from the commits since the last release that changed the addon, the biggest wins: `feat!:` or `BREAKING CHANGE` major, `feat:` minor, anything else patch (with no release yet, it counts up from 0.0.0),
2. runs the tests,
3. stamps the version into the `.toc` inside the zip and checks every file it loads is there,
4. publishes a GitHub release tagged `v<version>` with `MenuBarButton-<version>.zip`, the commit messages since the last release as its notes.

Merges that only change docs, tests or workflows release nothing.
