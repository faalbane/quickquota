# QuickQuota

How much of your AI coding limits is left, and when they reset, in the menu bar of your Mac.

<img src="docs/card-dark.png" width="380" alt="The card: Codex, Claude Code, Antigravity and OpenRouter, each with a ring for every limit, the percentage that is left and the time until it resets">

- **Codex, Claude Code, Antigravity and OpenRouter** next to each other, in the order you like.
- **The lowest percentage in the menu bar.** Click the gauge for all of them, right-click it for the menu.
- **Small tiles that stay on top of your windows**, in a row or a column. Drag them anywhere, or hide them.
- **Honest numbers.** Everything says how old it is. Old numbers turn grey, and a limit whose reset time has passed is full again.
- **A notification** when a limit is low and when it is full again, if you turn it on.

<img src="docs/tiles-dark.png" width="276" alt="The floating tiles: four small rings in a row">

Free and open source. Needs macOS 14 or later, on Apple silicon or Intel.

## Install

Download the DMG from the [latest release](https://github.com/faalbane/quickquota/releases/latest), open it and drag QuickQuota to Applications.

Or with Homebrew: `brew install --cask faalbane/nextup/quickquota`

## Where the numbers come from

QuickQuota asks the tools you already have, in the way that each of them offers. It never reads your logins, tokens or cookies, your prompts, or your code.

| Provider | What QuickQuota does | What goes online |
| --- | --- | --- |
| Codex | Starts `codex app-server` for a moment and asks it for `account/rateLimits/read`. When it refuses, `account/read` tells whether you are signed in. | Codex asks OpenAI, with its own login. |
| Claude Code | Reads the limits that Claude Code hands to its status line, once you connect it. Runs `claude auth status` to see whether you are signed in, once an hour as long as you are. | QuickQuota sends nothing. The numbers come with the answers that Claude Code gets anyway. |
| Antigravity | Runs `agy usage --json`. When that fails, `agy login --status` tells whether you are signed in. | Antigravity asks Google, with its own login. |
| OpenRouter | Asks `openrouter.ai/api/v1/key` and `/credits` about the API key you give it. | Your key, to openrouter.ai and nowhere else. |

It asks when you open the card, after your Mac wakes up, and every 10 minutes otherwise (or 5, or 30). It does not ask while the display sleeps. QuickQuota has no account, no analytics and no server of its own.

To find the tools, QuickQuota asks your login shell once each time it starts, and looks in the folders that Homebrew, npm, nvm, Volta, mise, asdf, Bun and pnpm use. You can also choose a tool yourself in Settings.

If you click Sign in, it opens Terminal with the tool's own command: `codex login`, `claude auth login` or `agy login`. To see whether it is connected to Claude Code, it looks at the status line setting in `~/.claude/settings.json` and uses nothing else from that file.

## The connection to Claude Code

Claude Code tells its limits to nobody but its [status line](https://code.claude.com/docs/en/statusline), so that is where QuickQuota listens. This happens only after you click **Connect**.

<img src="docs/settings-dark.png" width="520" alt="The settings window: a switch for every provider, where its tool was found, and the connection to Claude Code">

Connecting changes one thing: the `command` of `statusLine` in `~/.claude/settings.json`. A short script of QuickQuota's goes in front of the command you have:

```sh
{ "$HOME/Library/Application Support/QuickQuota/claude-status-line.sh" --pass-on || cat; } | { your command

}
```

The script hands Claude Code's status to QuickQuota, which keeps the limits and drops the rest. Your command gets the same status, and you see what it prints, as before. If you have no status line, the setting runs only the script, and you get a short line like `5 h 76% left, week 59% left`.

Everything else in the file stays as it is, down to the spaces. A file that is not valid JSON is not touched. If you delete QuickQuota without disconnecting, your own status line keeps working, and so it does on other Macs that share the file.

**To undo it**, click **Disconnect** in Settings. That puts the setting back as it was and deletes the script. To do it by hand, take away what is around your own command.

Claude Code sends limits only for a subscription, and only while you use it. That is why its numbers can be older than the others, and why they come with your next message after you connect.

## What it keeps

In `~/Library/Application Support/QuickQuota`: the script and the last limits from Claude Code, both only while you are connected. Your OpenRouter key is in your login Keychain. Everything else is ordinary app settings.

## When something is missing

- **A tool was not found:** choose it in Settings, under Location.
- **Antigravity shows an error:** run `agy update`. QuickQuota needs version 1.5.22 or later, and 1.5.28 for signing in.
- **Claude Code is connected, but no numbers come:** send it a message first. If there are still none, look whether the project you are in has a `statusLine` of its own in `.claude/settings.json`, whether `disableAllHooks` is on, or whether `CLAUDE_CONFIG_DIR` points to another folder. In all three cases Claude Code does not run the script.
- **OpenRouter shows no percentage:** a key without a limit has nothing to run out of. The card shows what it has spent.

## Build it yourself

You need Xcode 16 or later.

```sh
swift build && swift test
swift run QuickQuota --demo            # made-up numbers, starts nothing and changes nothing
packaging/build_app.sh                 # dist/QuickQuota.app
```

The code is small and has no dependencies. `Providers` holds one file for each place the numbers come from, `Claude` the connection to the status line, and `Tools` finds and runs the command line tools. The tests use fake tools and a temporary home folder.

## License

[MIT](LICENSE). Made by [NextUp Technologies](https://nextuptechnologies.co/mac).

Not affiliated with or endorsed by OpenAI, Anthropic, Google or OpenRouter.

---

## Agent Onboarding & Contributor Reference

> **Agent Quick Start:** Read this `README.md` before editing code. See `AGENTS.md` and `CLAUDE.md` for universal contributor norms.

### Overview & Live Status
- **Repository:** `faalbane/quickquota` (Public, default branch `main`)
- **Primary Stack:** Swift / Apple macOS or iOS, Shell scripts
- **Live URLs / Domains:** Use only endpoints explicitly documented in this repository or its workflows (none fabricated).

### Repository Map
| Path | Role |
|---|---|
| `LICENSE` | Repository directory or file |
| `Package.swift` | Swift Package Manager manifest |
| `README.md` | Primary repository overview and agent onboarding |
| `Resources` | Repository directory or file |
| `SECURITY.md` | Documentation file |
| `Sources` | Swift package source files |
| `Tests` | Swift package test files |
| `docs` | Project documentation and design notes |
| `packaging` | Release packaging and smoke-check scripts |

### Local Setup & Verification
```bash
swift build
swift test
packaging/release.sh --dry-run
```

### Environment & Secrets (Names Only)
Never commit, print, echo, or paste real secret values.

**GitHub Actions Secret Names:**
- None currently configured in GitHub Actions secrets (`gh secret list` returned none).

**Detected Environment Variable Names:**
- None detected in top-level manifests or `.env.example`.

### CI/CD, Deployment & Rollback
- `ci.yml` (CI): triggers on push, pull_request.
- **Rollback:** Never force-push `main`. Roll back by reverting the offending commit on `main` (`git revert --no-edit <sha> && git push origin main`).

### Persistent State Guardrails & Contributor Rules
- Never commit `.env` files, API keys, credentials, or production user data.
- Keep persistent state outside deploy/build output directories when deploying to hosts or VMs.
- Run local verification checks before pushing, and update this `README.md` whenever architecture, commands, workflows, or env/secret names change.
- Keep documentation and user-facing text free of em dashes and en dashes.
