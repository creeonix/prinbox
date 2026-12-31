# Manual checklist

The checks automated tests cannot cover: they need a real menu bar, a real keyboard and a real login.
Run them before a release.

- [ ] The popover opens anchored under the icon; the tiling window manager leaves it alone.
- [ ] The popover draws above bars that use the pop-up window level (for example OmniWM's workspace bar).
- [ ] Clicking outside closes the popover.
- [ ] ↑/↓ move the selection, Enter opens a PR and closes the popover, S snoozes, U unsnoozes, R refreshes, Esc closes.
- [ ] After Esc (or closing with the shortcut), typing goes to the app you were in before.
- [ ] Clicking the icon while the popover is open closes it (it does not reopen).
- [ ] Row tooltips (full owner/name) draw above the popover.
- [ ] Enter on a section header folds and unfolds it; the fold state survives a relaunch.
- [ ] The global shortcut opens the popover from another app; recording a new shortcut works; removing it works.
- [ ] Running a second PRInbox copy: its Settings reports the shortcut as unavailable.
- [ ] Launch at login: the toggle turns on, System Settings > General > Login Items lists PRInbox, and it starts after logging in again.
- [ ] Offline (network off): the icon turns red with `!`, and the popover keeps the last data with an "Offline" line.
- [ ] After sleep and wake with a working network, the icon does not turn red.
- [ ] Signed out (`GH_CONFIG_DIR=$(mktemp -d) /Applications/PRInbox.app/Contents/MacOS/Prinbox`): red `!`, and the popover shows "Sign in to the GitHub CLI" with a working Copy button.
- [ ] gh missing: with `"ghPath": "/nonexistent"` in a settings file passed through `--settings`, the popover shows the "gh not found" steps naming `~/.config/prinbox/settings.json`.
- [ ] After fixing gh (for example `gh auth login`), the popover returns to the inbox within about 10 seconds without a click.
- [ ] `make install VERSION=0.0.1`: after the first refresh the icon shows the up-arrow badge, the popover shows "PRInbox x.y.z is available", the right-click menu has "Download PRInbox x.y.z…", and all open the release page. `make install` (real version) clears them.
- [ ] The popover is 460 pt wide, still opens under the icon, and the tiling window manager leaves it alone.
- [ ] On the live account, org badges show the organization's real avatar after the first refresh; author avatars still load.
- [ ] Hovering a mark shows its meaning (for example "CI running", "4 comments").
- [ ] Settings > Group by organization: rows regroup under separators with a color dot, name and count; ↑/↓ walk the rows in the displayed order; turning it off restores the flat order.
- [ ] Settings > Show organization avatars off hides the badges; on shows them again.
- [ ] Start recording a shortcut, leave Settings with the back button: the old shortcut opens the popover again at once.
- [ ] Change the login item in System Settings > General > Login Items, reopen Settings: the toggle shows the new state.
- [ ] With the network off, open the popover (initials show); turn the network on, wait five minutes, reopen: avatars load.
- [ ] S on a selected PR moves it to Waiting on others with the moon glyph and "Snoozed"; the selection lands on the next row; the badge count drops.
- [ ] U on the snoozed row brings it back to its section with its original waiting time.
- [ ] Right-clicking a row opens the menu inside the popover; Open on GitHub, Snooze until it changes (Unsnooze on a snoozed row) and Copy link work.
- [ ] A snooze survives quitting and relaunching PRInbox; `~/Library/Application Support/prinbox/state.json` lists it.
- [ ] Pushing a commit (or commenting) on a snoozed PR wakes it on the next refresh, marked with the bar.
- [ ] `Prinbox --print` shows the snoozed PR under Waiting on others as "· Snoozed".
- [ ] After a change on GitHub, the row shows the bar at its edge and the header says "· 1 new"; closing and reopening the popover clears both.
- [ ] Settings > Notify about new review requests and replies: turning it on shows the macOS permission prompt; declining shows the note under the toggle.
- [ ] With the popover closed, a new review request gives one banner (title, org/repo); clicking it opens the PR. Two at once give one banner that opens the popover.
- [ ] Nothing fires while the popover is open; the rows get the bar instead.
- [ ] Settings > Compact rows: the new-row bar sits at the row's left edge, not floating beside the indent.
- [ ] `swift run PrinboxApp` with notifications on does not crash, and Settings says they are not available.
- [ ] Settings > Compact rows: every section shows one-line rows with the age; ↑/↓ and Enter still work; turning it off restores the full rows.
- [ ] VoiceOver reads an organization separator as "acme, 3 pull requests".
- [ ] Clicking an older banner while the popover is open opens that PR; the popover closes on its own when the browser comes to the front.
- [ ] Replies to you appears for a PR where someone answered your review thread, sits between Needs your review and Take another look, and its row shows the blue comment bubble with the total count; hovering the bubble names the threads waiting for you.
- [ ] Replying in that thread (or the author resolving it) removes the PR from Replies to you on the next full refresh (within 15 minutes).
- [ ] A PR of yours with an unanswered reviewer thread sits in Your PRs with the blue bubble; answering the thread moves it back.
- [ ] S on a Replies row parks it; a new reply in your thread wakes it, marked with the bar. Your own reply while it is snoozed does not wake it.
- [ ] A snoozed PR of yours wakes when someone approves or requests changes; a snoozed review request wakes when the author re-requests your review.
- [ ] Settings > Follow review threads off: Replies to you disappears after one refresh and the unified log shows a cheaper fetch (fewer points); on brings it back.
- [ ] The unified log (`log stream --predicate 'subsystem == "io.github.creeonix.prinbox"'`) shows "fetch unchanged: 1 request" on a quiet refresh and a full fetch at most every 15 minutes.
- [ ] On a GitHub 5xx the warning line shows "Status page"; clicking it opens githubstatus.com and closes the popover.
- [ ] Two review requests arriving in separate refreshes give one banner in Notification Center, the newer one replacing the older.
- [ ] A banner for a reply says "Replies to you" and opens the PR.
- [ ] A PR that keeps changing while it sits in Needs your review gives one banner when it arrives, not one per refresh.
- [ ] `--print` prints a Replies to you row with "Awaiting your reply" and an own row with "Open threads".
- [ ] After upgrading from 0.3.1, `~/Library/Application Support/prinbox/state.json` still lists the earlier snooze and the app reads it.
- [ ] The first right-click on a row after the popover opens shows the row menu; the popover stays open.
- [ ] Dismissing a row menu by clicking in another app closes the popover; choosing Copy link keeps it open.
- [ ] After upgrading from 0.4.0, the first launch moves the settings: `defaults read io.github.creeonix.prinbox` reports no settings keys and `~/.config/prinbox/settings.json` holds the former values; every switch in Settings is as before.
- [ ] Toggling a switch in Settings rewrites `settings.json` and keeps a key added by hand; a hand edit (for example `"compactRows": true`) takes effect at the next launch.
- [ ] `prinbox inbox --format tmux` beside the running app prints the badge count; `--verbose` shows `fetch unchanged: 1 request` on the second run.
- [ ] `prinbox snooze <id>` from a terminal: on the next popover open the row sits in Waiting on others as Snoozed and the badge dropped; `S` on a row in the popover shows `"snoozed" : true` in `prinbox inbox --cached` at once.
- [ ] After quitting and relaunching, the popover shows rows immediately with the earlier "updated HH:MM"; a review request that arrived while the app was quit gives one banner after the launch.
- [ ] `prinbox inbox --cached --format lines | fzf --delimiter '\t' --with-nth 3..7` lists the rows; `prinbox open <id>` opens the PR in the browser.
- [ ] With the network off: `prinbox inbox --format json` prints the cached rows with `"error"` set and exits 1; `--format waybar` exits 0 with the `error` class.
- [ ] Signed out (`GH_CONFIG_DIR=$(mktemp -d) prinbox inbox`): exit 3 and the sign-in steps on stderr.
- [ ] On the live account, a stacked pair (if one exists) shows `· stack 1/2` and `· stack 2/2` on adjacent rows, and the tooltip of the upper one says "stacked on #N".
- [ ] `claude mcp add prinbox -- prinbox mcp`, then ask Claude Code what is waiting on you: the rows match the popover and `--verbose` (or the unified log) shows one request.
- [ ] Ask twice within a minute: the second answer says `"source" : "cache"` and GitHub was not contacted.
- [ ] With the popover open, ask the agent to snooze a PR: the row moves to Waiting on others and the count drops within a second; `U` on it in the popover shows `"snoozed" : false` in the agent's next `get_inbox`.
- [ ] Signed out (`GH_CONFIG_DIR=$(mktemp -d)` in the server's environment), ask for the inbox: the agent reports the sign-in steps.
- [ ] Settings > Only direct review requests: a PR requested through a team leaves Needs your review on the next refresh (when the live account has one); off brings it back.
- [ ] Settings > Hide draft pull requests: other people's drafts disappear, yours stay in Waiting on others.
- [ ] After upgrading from 0.5.0, the first refresh is an unchanged check (the log says `fetch unchanged: 1 request`), not a full fetch: the old `cache.json` is still trusted.
- [ ] Open Settings: a Scope group follows Follow review threads with "Only direct review requests" and "Hide draft pull requests", each with its caption.
- [ ] With the popover open, run `prinbox snooze <id>` in a terminal: the row moves to Waiting on others and the count drops within a second (the directory watcher), without reopening the popover.
- [ ] The filter icon in the header opens a menu grouped by owner; clicking `acme/*` narrows every section to
  that owner within seconds, the strip under the header reads `acme/*`, and the icon is filled.
- [ ] In the menu a repository under a pinned owner is checked and dimmed; clicking a second entry adds it; the
  strip's pull-down reopens the menu.
- [ ] The [x] on the strip clears the filter: the whole inbox returns, the strip disappears, the icon is an outline.
- [ ] `F` opens the menu; the arrow keys and Return pick an entry; Esc closes it.
- [ ] With a filter that leaves nothing, the empty state says "Nothing waiting on you in acme/*."
- [ ] `prinbox inbox --cached` and the agent's next `get_inbox` show `"defaultRepositories" : ["acme/*"]` and the
  same rows as the popover.
- [ ] After quitting and relaunching under a filter, the menu still lists every owner of the unfiltered inbox.
- [ ] After upgrading from 0.6.0, the first refresh is an unchanged check (the log says `fetch unchanged: 1 request`).
- [ ] `:Prinbox` in Neovim, `M-x prinbox` in Emacs and `prefix + P` in tmux list the rows; `s` (or `ctrl-s`) on a
  row moves it to Waiting on others in the popover within a second; Enter opens the pull request.
- [ ] The Neovim count and the Emacs mode line show the badge; `#{prinbox_status}` in the tmux status line too.
- [ ] `prinbox install omniwm`, then prinbox added to OmniWM's bar: the count matches the menu bar, the dropdown opens
  under the icon, and clicking a row opens the pull request and closes the dropdown. A second run says `unchanged`.
- [ ] On the live account, a PR you approved whose author pushed since sits in Take another look with a green wash
  and "N commits since you approved" (or "rewritten since you approved"); Enter lands on GitHub's "files" tab
  showing only the changes since your review.
- [ ] Settings > Color rows by your verdict: Title colors the titles instead; None shows today's rows. Both in
  light and dark mode (System Settings > Appearance).
- [ ] Settings > Show what moved since your review off: the fact line shows `+N −M` again.
- [ ] Settings > Show reviewed pull requests: a Reviewed section appears at the bottom (folded on a fresh install;
  an existing `foldedSections` keeps its own state); unfolded it lists every open PR you reviewed with "You
  approved" or "You requested changes"; off removes it; the badge never changes.
- [ ] After upgrading from 0.7.0, the popover shows the cached rows at launch, the first refresh is a full fetch
  (not an unchanged check) and gives no banner, and `~/Library/Application Support/prinbox/cache.json` says
  `"version" : 2` afterwards.
- [ ] `prinbox inbox --all --cached --format lines | grep -c '^'` is 3 more than without `--all` (when three
  reviewed PRs are open); the url column of a pushed-since row ends in `/files/<oid>..<oid>`.
- [ ] Ask the agent for the inbox with `all: true`: it lists the Reviewed section.
- [ ] `:Prinbox` with `all = true`, `M-x prinbox` with `prinbox-all`, `prefix + P` with `@prinbox_all on` list the
  Reviewed section; Enter on a pushed-since row opens the diff since your review.
- [ ] After the release: `brew upgrade creeonix/tap/prinbox-cli` and `prinbox --version` says 0.8.0.
