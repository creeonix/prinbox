# prinbox for OmniWM

A widget for [OmniWM](https://github.com/OmniNull/OmniWM)'s bar: the pull-request symbol with the count, and the inbox
as a dropdown under it, in your bar's palette. Written against OmniWM 0.9.7; it needs the `prinbox` command
(`brew install creeonix/tap/prinbox-cli`, signed in through `gh auth login`).

OmniWM can also mirror the app's own icon (Menu Bar Apps in its bar settings), but by default that shows
"Unavailable": it draws an app's menu, and PRInbox opens a popover. With **On click** set to **Native** the popover
opens, under the real icon the bar covers. The widget has neither problem.

## Install

```sh
prinbox install omniwm
```

It writes the widget into `~/.config/omniwm` (or `$XDG_CONFIG_HOME/omniwm`): `prinbox.luau` and
`shell/widgets/prinbox/init.luau`. It creates `init.luau` when you have none; an existing one is never edited, and the
command prints the line to add:

```lua
require("./prinbox")
```

OmniWM has no command that places a widget, so the last step is yours, once: add **prinbox** in **Settings > Styles &
Widgets > Bar > Add Widget…**, or put `"prinbox"` in a lane of `shell/shell.luau`.

Run it again after upgrading `prinbox` to update the widget; OmniWM reloads the files by itself. The two widget files
are replaced, so edits to them are lost.

To remove it, take the widget off the bar and the line out of `init.luau`, then delete the two files.

## Use

- **The bar:** the count of what waits on you; dimmed with no number when nothing does; red with `!` when the last
  fetch failed (the tooltip says why); `…` until the first run finishes.
- **Click:** the sections of the inbox. A row opens its pull request, or GitHub's diff since your review when there is
  one; "N more on GitHub" opens the section's page; the arrow fetches now and takes the accent
  color until the answer is in (it also turns, unless animations are off in OmniWM).
- **Colors:** the reason a row is there is red when something is broken (CI, conflicts, changes requested), yellow
  when someone wants an answer and green when it can merge. A green or red row is one you approved or requested
  changes on, as in the app.
- **Right-click:** the app's own menu (Refresh, Quit), when PRInbox.app is installed.
- **PRInbox: Refresh** is also in OmniWM's command palette.

Snoozing and settings stay in the app's popover (⌃⌥P by default).

## How it works

An OmniWM widget cannot run a program, so there are two files. `prinbox.luau` runs
`prinbox inbox --format json --max-age 420` every 30 seconds and publishes the JSON as shell variables
(`prinbox.head`, `prinbox.1` and up, `prinbox.problem`); the widget draws them. PRInbox.app
refreshes the shared cache every 5 minutes, so beside it these calls normally do not reach GitHub; without it they
fetch once every 7 minutes. After a failed fetch the widget waits before it asks GitHub again: 15 minutes when rate
limited, 1 when signed out, 5 otherwise. The refresh arrow asks at once.

## When something is wrong

| What you see | Why |
|---|---|
| `prinbox: command not found` | the command is not in `~/.local/bin`, `/opt/homebrew/bin` or `/usr/local/bin` |
| `…` that never goes away | `init.luau` does not load `prinbox.luau`; OmniWM shows a notice when it fails to load |
| `prinbox prints JSON version …` | the command is newer than the widget: run `prinbox install omniwm` |
| no icon at all | `omniwmctl query shell-widgets` prints the widget's state and error |

The widget reads only what the command prints: titles, logins, URLs, counts and dates, never comment text.
