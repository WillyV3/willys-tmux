# willys-tmux

My tmux setup. Sessions over windows, menus over memorized keybinds, auto-restore between reboots.

Built for a specific workflow: multiple long-running project sessions (each one a neovim + claude + terminal), switched via a popup session picker, persisted across reboots with resurrect + continuum. Nothing fancy — just the pieces stitched together cleanly.

## The mental model

Tmux has three nested things: **sessions → windows → panes**. Most tutorials teach all three and you end up juggling everything. I skip the middle layer.

- **Session = one project.** `omarchy`, `buildnow`, `cie`, etc. Each session's panes all sit in that project's directory.
- **Pane = one tool.** Inside a session I usually have 3 panes: neovim on the left, claude in the top-right, terminal on the bottom-right.
- **Windows = basically ignored.** Every session has one window. If I want "another view," I make another session.

Why: session-level switching is fast with a popup picker, and it composes cleanly with other tools that are per-project anyway (claude-peers agents, git, direnv, etc.). Windows-inside-sessions is an extra navigational layer I don't need.

## Install

```bash
git clone https://github.com/WillyV3/willys-tmux ~/src/willys-tmux
mkdir -p ~/.config/tmux/scripts
cp ~/src/willys-tmux/tmux.conf ~/.config/tmux/tmux.conf
cp ~/src/willys-tmux/scripts/*.sh ~/.config/tmux/scripts/
chmod +x ~/.config/tmux/scripts/*.sh
```

Install the tmux plugin manager (tpm), then reload:

```bash
git clone https://github.com/tmux-plugins/tpm ~/.config/tmux/plugins/tpm
tmux source-file ~/.config/tmux/tmux.conf
```

Inside tmux, hit `prefix + I` (capital i) to install the plugins listed in the config.

Default prefix is `Ctrl+b` unless you change it. Everything below assumes you know what "prefix" means.

## What you get

### Sessions workflow

- `prefix + s` — opens a **popup session picker** (custom `session-switcher.sh`, built on fzf). Fuzzy search at the top; sessions listed most-recently-used first with window count and running programs; a live preview of the highlighted session's windows and panes. Enter switches. Type a name that matches nothing and press Enter to create that session. `ctrl-x` kills the highlighted one. Colours are read from the active Omarchy theme every time it opens. This is the single most-used shortcut in my setup.
- `prefix + n` / `prefix + p` — next / previous session, for when you just want to cycle without opening the picker.
- `prefix + t`, then `n` — **new named session** prompt. Creates a session with a name you type. I make one per project.

### Menus (the good stuff)

Tmux has a built-in `display-menu` that nobody uses because the syntax is ugly. It's actually great once you have a few.

- `prefix + e` — **dotfiles menu**. Jump straight into editing `.bashrc`, `tmux.conf`, or the kitty config in a floating nvim popup. Closes cleanly when you exit.
- `prefix + t` — **TUI apps menu**. Pops open a menu with numbered keys for launching my most-used terminal apps (todobi, vinw, slaygent, claude, gittui, opencode, crush). Each launches in a floating popup at a sensible size. Same menu has a "new session" option at the bottom.
- `prefix + g` — **lazygit popup**. Opens lazygit over the current pane in a floating popup, scoped to the current directory. Closes back to your pane on exit. I use this constantly.
- `prefix + b` — **next wallpaper** (omarchy-specific: runs `omarchy-theme-bg-next`).

All menus are cancelable with `q` or escape.

### Session persistence

Two plugins handle this together:

- **tmux-resurrect** captures the full tmux state (sessions, panes, cwds, command history) on demand: `prefix + Ctrl+s` to save, `prefix + Ctrl+r` to restore.
- **tmux-continuum** runs resurrect in the background every 15 minutes AND restores automatically on tmux start.

The config has `@continuum-restore 'on'` and `@resurrect-capture-pane-contents 'on'` set. Translation: when your machine reboots or tmux dies, you get your sessions back — including the scrollback contents in each pane, which is the killer feature.

What's NOT restored: running processes inside the panes (nvim, claude, etc.) come back as empty shells. You have to re-run them. Resurrect can restore a configurable list of processes but I leave it off — cleaner start.

### Pane navigation (vim keys)

Because the `h/j/k/l` keys are in my nvim muscle memory:

- `prefix + h/j/k/l` — move between panes (left / down / up / right)
- `prefix + H/J/K/L` — resize the current pane by 5 cells in that direction (repeatable — just keep hitting it)

### Config reload

- `prefix + r` — source tmux.conf and flash a confirmation. Plus **tmux-autoreload** is in the plugin list, which means edits to tmux.conf reload themselves on save. I still use `prefix + r` because muscle memory.

### Status bar

- Top-positioned (it reads more naturally than bottom for me).
- Left: session name + user@host.
- Center: window list (stays tiny since I only have one window per session).
- Right: live CPU% + RAM% with color thresholds (green under 50%, yellow to 80%, red above) + time + date.
- CPU/RAM come from the two tiny scripts in `scripts/`. They're 10 lines each. Rewrite or delete if you don't want them.

### Other plugins in the config

- **tmux-sensible** — the minimum "please make tmux not weird" settings. Start with this in any tmux config.
- **tmux-logging** — `prefix + shift+p` to start logging the current pane to a file. I use it when I want to capture a long-running build output.
- **tmux-autoreload** — watches tmux.conf for changes and reloads. Edit, save, bounce back to tmux, config is already live.
- **extrakto** — `prefix + tab` opens a picker showing every URL / path / hash / word visible in the pane so you can fuzzy-pick one and paste or open it. Excellent once you use it a few times.
- **tmux-cpu** / **tmux-battery** — status bar components, optional.

## The session-switcher script

This is the one custom script worth reading — it's what powers `prefix + s`. It does:

1. Lists all tmux sessions except the current one.
2. For each session, computes the pane count, the unique working directories, and any running processes that aren't just a shell.
3. Formats one line per session like: `buildnow │ 1 win │ /home/willy/projects/buildnow │ claude, nvim`.
4. Feeds that into `gum choose` (pretty) if available, else `fzf` (also pretty, more common).
5. Switches to whichever session you pick.

It's 50 lines of bash in `scripts/session-switcher.sh`. Reads like english. Tweak to taste — if you want the current session shown too, remove the skip-current-session check near the top.

## How I actually use it day to day

Typical state on my laptop: 4-6 tmux sessions, each one a project. Inside each session: one window, three panes. Left pane is neovim pointed at the project. Top-right is claude (the CLI). Bottom-right is a shell for ad-hoc commands.

I switch projects with `prefix + s`, pick from the popup, and I'm in a different project with all state intact — including claude's context if the session has been running. When I close the laptop and reopen a day later, continuum has already re-launched tmux and restored everything except the CLI processes; I just start them back up.

Claude-specific note: each tmux session runs its own claude instance, and each instance is a separate peer on the claude-peers network with its own stable agent name. So switching tmux sessions also means switching which agent is talking — `buildnow` session = mark, `omarchy` session = jim, etc. That's not a tmux thing but it explains why one-session-per-project matters to me.

## Things I don't use (that you might want)

- **Windows.** If you prefer tabs-inside-sessions, un-ignore the window layer. tmux will be fine.
- **Copy mode keybinds.** I didn't bind any vim-style copy mode stuff. If you want it: `setw -g mode-keys vi` + the standard `v`/`y` bindings.
- **More status bar plugins.** tmux-plugins has a ton (weather, online-status, etc.). I kept it minimal because a noisy status bar is a distraction.

## Credits

- Plugin manager: [tmux-plugins/tpm](https://github.com/tmux-plugins/tpm)
- Resurrect + continuum: [tmux-plugins/tmux-resurrect](https://github.com/tmux-plugins/tmux-resurrect), [tmux-plugins/tmux-continuum](https://github.com/tmux-plugins/tmux-continuum)
- Extrakto: [laktak/extrakto](https://github.com/laktak/extrakto)
- Autoreload: [b0o/tmux-autoreload](https://github.com/b0o/tmux-autoreload)

The menu syntax and popup patterns are straight from the tmux man page — `man tmux` and grep for `display-menu` and `display-popup` if you want to build your own.

## License

MIT. Take what's useful, change what isn't.

## Omarchy theme integration

`omarchy/tmux-chrome` is an Omarchy `theme-set` hook. It colours tmux's popups, messages,
pane borders and copy-mode selection from the active theme (via `omarchy-theme-color`), and
`tmux.conf` runs it once at server start so a fresh server is themed before the first switch.

```bash
omarchy hook install theme-set omarchy/tmux-chrome
```

`popup-style` is given a real background on purpose: with `bg=default` tmux treats popups as
see-through and redraws the whole overlay on every status refresh, which visibly flickers when
`status-interval` is 1 second.
