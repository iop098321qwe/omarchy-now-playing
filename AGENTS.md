# AGENTS.md

## Purpose

This file guides AI coding agents working in `omarchy-now-playing`.
All work must follow best practices and industry standards where
applicable.

## Scope

This file covers repository-wide expectations for code, docs, and git
work.
It does not replace verified instructions in source files, tooling
configs,
or release automation.

## Formatting Rules

- Limit lines to 80 characters.
- Allow exceptions for URLs, code blocks, tables, hashes, and unbreakable
  commands. Call out exceptions inline.

## Quick Start

- Read `README.md` first for project context and setup notes.
- Run `git status --short --branch` before editing to confirm repo
  state.
- Run `git diff --stat` before committing to review the change scope.
- Run `omarchy plugin validate <staging-directory>` on a clean copy of
  the tracked files. The validator rejects symlinks, including local npm
  bin links.

## Environment

- Git is required for day-to-day work in this repository.
- The widget runs in Omarchy's Quickshell session; it needs no build step.
- npm installs Commitlint and Husky. Python installs Zensical.
- Verification needed: minimum supported Omarchy and Quickshell versions.

## Repository Overview

- `Panel.qml` and `manifest.json` define the widget at the repository root.
- `i18n/` holds translations; `docs/` holds the guides and site pages.
- `site/` is generated Zensical output.

## Tracked Files Overview

- `.github/workflows/docs.yml`: Build and deploy documentation to Pages.
- `.gitignore`: Ignore local tooling dependencies.
- `.husky/commit-msg`: Validate commit messages.
- `.versionrc.cjs`: Release-note sections and release effects.
- `AGENTS.md`: AI coding agent instructions for this repository.
- `LICENSE`: Project license text.
- `Panel.qml`: Bar widget, keyboard panel, and playback controls.
- `README.md`: Project introduction and documentation links.
- `commitlint.config.cjs`: Conventional Commit rules.
- `docs/audio.md`: Player volume and system mute.
- `docs/bar-and-shortcut.md`: Bar appearance and global shortcut.
- `docs/controls.md`: Playback shortcuts.
- `docs/index.md`: Documentation landing page.
- `docs/installation.md`: Installation and first use.
- `docs/media-sources.md`: Select players and return to their windows.
- `docs/spotify-playback.md`: Spotify queue and Liked Songs.
- `docs/spotify-setup.md`: Spotify authorization.
- `docs/spotify-troubleshooting.md`: Reconnection and authorization help.
- `docs/troubleshooting.md`: Troubleshoot playback and bar display.
- `done.txt`: Root completed task list placeholder for bootstrap workflows.
- `i18n/en.json`: English text and shortcut hints.
- `inbox.txt.tuxedo-lock`: Blank Tuxedo inbox lock placeholder.
- `manifest.json`: Omarchy plugin metadata and widget entry point.
- `media_icon.py`: Bounded HTTPS favicon and playback artwork downloads.
- `package-lock.json` and `package.json`: Locked npm tooling dependencies.
- `site/`: Generated documentation output; individual files omitted.
- `spotify_library.py`: Spotify authorization, queue, and library helper.
- `todo.txt`: Root task list placeholder for bootstrap workflows.
- `zensical.toml`: Documentation site configuration and navigation.

## Architecture

- Omarchy loads `Panel.qml` from the manifest. The panel reads track
  metadata and controls playback through Quickshell's MPRIS integration.
- Application volume uses matching PipeWire playback streams when
  available and falls back to MPRIS volume otherwise.
- The panel caches Spotify's Web API queue for the track wheel and
  follows playback changes through MPRIS.

## Commands

- `git status --short --branch`: show the current branch and worktree
  state.
- `git diff --stat`: review the size and spread of pending changes.
- `git log --oneline --decorate -5`: inspect recent commit history.
- `omarchy plugin validate <staging-directory>`: validate the staged plugin.

## Testing

- Validate the manifest and exercise keyboard controls in a running Omarchy
  session. No automated plugin test suite is configured.
- For docs-only changes, check navigation targets, relative links, and
  `git diff --check` without building the site.

## Linting and Formatting

- Run `npm ci` to install the Commitlint tooling and Husky commit hook.
- Keep changes minimal and consistent with the existing code style.

## CI and Release

- Reserve Zensical builds for release publishing. GitHub Actions builds
  and deploys on pushes to `main` or `master` when GitHub Pages is
  configured for GitHub Actions.
- Edit `docs/` and `zensical.toml` for documentation changes. Do not run
  local site builds or manually change generated files in `site/`.

- Use Conventional Commits for every authored commit, including
  documentation: `type(scope): subject`. Omit the scope when it
  would merely repeat the subject.
- Choose the type by impact: `feat` for a new capability, `fix` for
  corrected behavior, `docs` for user-facing documentation, `chore` for
  `AGENTS.md` maintenance, and `build` or `ci` for tooling or pipeline
  changes. Do not relabel a change to make it appear in the changelog.
- Write the subject as a standalone release-note entry. Use an
  imperative verb and name the concrete outcome and affected area.
  Avoid vague entries like "update docs" or "fix bug".
- For documentation, describe what readers can now do or understand.
  For example: "docs: explain how to verify printer cleanup".
- For code, describe the behavior people gain or the problem resolved.
  For example: "feat(install): support per-user installs" and
  "fix(install): retry downloads after a network timeout".
- Explain motivation or migration details in the body. Before committing,
  read the subject on its own: changelogs and release notes may omit the
  body and pull request description.
- Mark breaking changes with `!`; add a `BREAKING CHANGE:` footer
  when readers need migration instructions.
- Check the repository's release configuration before predicting what
  will appear. The CBC defaults show Features, Bug Fixes, Performance
  Improvements, and Documentation. Only the first three drive version
  bumps.
- Never create, edit, or update `CHANGELOG.md` manually.
- `CHANGELOG.md` is generated and maintained by release tooling only.
- If release automation adds or changes generated files, let the
  tooling own those updates.

## Conventions

- Use small, correct changes that fit the existing project structure.
- Amend small related corrections into the relevant commit when it is
  safe to rewrite the current branch.
- Agents must never read, create, edit, delete, move, stage, commit, or
  otherwise touch `todo.txt`. Only the user may modify it manually.
- Verify behavior from the actual codebase before documenting or
  changing it.
- In keyboard help, show unshifted letters in lowercase (`j`) and
  shifted letters in uppercase (`J`). Spell out `Shift` for keys
  without a case distinction (`Shift+Tab`), and keep other modifiers
  explicit (`Alt+h`).
- Keep `AGENTS.md` as instructions, not as a changelog, diary, or work
  log.
- Do not add update notes, status logs, or change summaries to
  `AGENTS.md`.

## Security and Compliance

- Never commit secrets, credentials, tokens, or private keys.
- Verify new dependencies, automation, and scripts before trusting
  them.

## Dependencies and Services

- An MPRIS player provides metadata and playback controls over the session
  bus. Capabilities vary by player.
- Spotify queue and library access require Python 3, Omarchy's browser
  launcher for authorization, and Spotify Web API access.
- Remote playback icons require Python 3 and curl.

## Troubleshooting

- If plugin edits do not hot-reload, run `omarchy-shell shell rescanPlugins`.

- If repo behavior is unclear, inspect tracked files and git history
  before making assumptions.
- If a generated or managed file changes unexpectedly, verify which
  tool owns it before editing.

## Refining Existing AGENTS.md

- Re-check every statement against the repository before keeping it.
- Remove stale, duplicated, or vague guidance.
- Replace placeholders with exact commands, paths, and verified
  workflows.
- Keep bullets short and easy for AI agents to scan.
- Preserve this section order when improving the file.

## Maintenance

- After any code, config, or doc change, verify that `AGENTS.md` still
  matches the repository.
- Commit `AGENTS.md` updates separately as `chore(agents)`. Use an
  imperative subject that names the instruction being changed.
- Remove stale instructions instead of appending historical notes.
