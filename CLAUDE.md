# Menu Bar Button

A World of Warcraft: Forever addon (Interface 16001, a modern client; its UI
looks to be the `camelot` game type in Blizzard's code, going by the menu
bar's border art). One button; clicking it
opens the game's menu bar (the micro menu) beside it like a drawer. It can
be moved and sized in Edit Mode. `README.md` describes what it does and every
file; `docs/decisions.md` says why it works the way it does, including ideas
tried and dropped: read both before changing anything.

It's meant to stay small. A new feature has to earn its place.

This addon is built the way all of Josh's addons are: read
`C:\Users\Josh\Dropbox\Projects\personal\wow-addon-development\playbook.md`
(and its `forever-notes.md` and `ui-principles.md`) before starting work.
Tooling and tests come from its `template/`. When you learn something about
the game, or a better way to work, say so, so it can be added there.

## Rules

- **No other addons, no libraries.** It needs nothing but the game. Build
  from the game's own templates and textures instead.
- **One folder.** Everything the addon needs lives in `MenuBarButton/`;
  everything else (tests, README, scripts, workflows) is for development.
- **The drawer holds the game's own menu bar, not copies.** It takes the
  real `MicroMenu` at login and keeps it, hiding the bar's usual place
  (`MicroMenuContainer`). Never take it while the game has it elsewhere
  (vehicles, pet battles); take it again when the game gives it back. Save
  nothing about it: with the addon off, the bar is where it always was.
- **Keep taint low.** Touch the game's frames as little as possible: hook with
  `hooksecurefunc`/`HookScript`, don't replace the game's functions, and
  don't call into Edit Mode beyond what's already there (see decisions).
- **Text** shown in game goes in the `L` table in `Core.lua`, from the game's
  own strings where it has them; every string there must be used.
- **Private.** The addon's table comes from the namespace (`ns`); the only
  globals are the saved variable and named frames (a test checks).
- **Blizzard's code is the reference.** Forever's UI source is the `forever`
  branch of github.com/Gethe/wow-ui-source (`Blizzard_MicroMenu`,
  `Blizzard_EditMode`). Read it to find out how the game behaves, and say
  what you found. Don't copy it.

## How we work

- **Pick a side.** When there are options, recommend one and say why, briefly;
  the developer may still choose differently. Push back when a request has a
  problem.
- **Just do clear, cheap work.** Ask first only when a change is big or costly
  to redo, or the request is ambiguous.
- **Be honest about what's untested.** The tests use a stub, not the game. Say
  which parts depend on game behavior you couldn't check, and what to look
  for in game. Never claim something works in game unless it was seen there.
- **Explain causes.** For a bug, say what actually went wrong before the fix.
- **Classic look.** Use the game's own look and behavior, not an "addon" look.
- **Comments say why.** Each file starts with what it's for; comments explain
  reasons and game quirks, not what the code obviously does.
- **Short replies.** End with what changed (a few bullets at most), what to
  check in game, the test count, then the commands. No recap.

## Every change

1. **Run the tests**, and add tests for what changed:
   ```
   pip install lupa
   python tests/test.py
   ```
   They load the addon into a stubbed client (`tests/wowstub.lua`, modelled on
   the game's micro menu and Edit Mode code); extend the stub when the addon
   uses something new.
2. **Never set the version.** `MenuBarButton.toc` says
   `## Version: @project-version@`, and stays that way: the release works the
   version out from the commit messages. The PR check fails if it changes.
3. **Update the README** and `docs/decisions.md` wherever the change shows.
4. If files were added or removed in `MenuBarButton/`, say to restart WoW
   rather than `/reload` (the game only reads the file list at startup).
5. **Suggest the commands** (see below). Don't commit, push or merge yourself.

## Releases come from commit messages

Merging into `main` releases the addon if anything in `MenuBarButton/`
changed since the last release (`.github/workflows/release.yml`). The version
comes from the commits that changed the addon since then
(`scripts/next-version.sh`), the biggest wins:

| Commit | Release | Example |
|---|---|---|
| `feat!: ...`, or `BREAKING CHANGE` in the body | major | 1.2.0 -> 2.0.0 |
| `feat: ...` | minor | 1.2.0 -> 1.3.0 |
| anything else that changed the addon | patch | 1.2.0 -> 1.2.1 |
| changes outside `MenuBarButton/` only | none | |

So **the commit message decides the release**: `feat` for something new a
player can see or do, `fix` for something that worked wrong, `refactor`,
`perf`, `docs`, `test`, `ci`, `chore` for the rest. One commit per change;
the release notes are the commit messages, so write them for players.

The PR check (`.github/workflows/test.yml`) runs the tests, fails any commit
that isn't a Conventional Commit, and notes what merging would release.

`deploy.bat` mirrors the addon into WoW and stamps the version from git
(`scripts/stamp-version.ps1`): `1.2.0` on a release, `1.2.0-3` three commits
past it. After a merge, `update.bat` brings the branch up to date with
`main`, fetches the tags and deploys.

## The commands

End every reply that changes files with one copyable code block, one command
per line (no `&&`, which fails in Windows PowerShell 5.1):

```
git add -A
git commit -m "feat: open the drawer from the button"
git push
.\deploy.bat
```

End with `.\deploy.bat` only when something in `MenuBarButton/` changed.
Keep git simple: no amends, rebases, squashes or force-pushes unless truly
necessary. The commit message is a short Conventional Commit: lowercase,
under about 50 characters, no period, no body.

Give a pull request's title and summary only when asked, or when the
developer is clearly ready to merge. Title: `<Type> - <Scope> - <Short
description>` (for example `Feat - Drawer - Open beside the button`).
Summary: what it's for, a few bullets, what merging releases.

A `CLAUDE.local.md` (not in git) may add personal steps; follow it too.
