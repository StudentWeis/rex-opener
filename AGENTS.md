# rex-opener

Lightweight macOS Launch Services bridge (`RexOpener.app`) that routes `Cmd + Click` `file://` opens from Rex to a configured opener command and forwards opens from all other apps to their original macOS default applications.

## Entry Points

- Environment & toolchain: macOS with Xcode Command Line Tools (`swiftc`, `codesign`); repository file checks use `hk` (>= 2.13.0), `uv`, and `python3`.
- Source & build: `main.swift`, `Info.plist`, and `build.sh` (builds `build/RexOpener.app`, ad-hoc signs it, and copies it to `${REX_OPENER_INSTALL_DIR:-$HOME/Applications}/RexOpener.app`).
- Local checks: run `swiftc -typecheck main.swift` for side-effect-free Swift validation, override `REX_OPENER_INSTALL_DIR` to a temporary directory if testing `./build.sh`, and run `hk check --all` for repository file checks (`hk install` enables the pre-commit hook).
- Documentation: user overview and setup instructions live in [README.md](./README.md).

## Working Constraints

- Read `main.swift`, `Info.plist`, `build.sh`, and `README.md` before editing; keep changes scoped to the request and preserve unrelated edits.
- Keep configuration, implementation, and documentation owning their own facts without duplicating CLI flags or file listings unnecessarily.
- Keep checks and fixes separate. Review diffs after any hook or formatter fix and never auto-stage files.
- Verify according to the scope of change and report actual checks run, unverified paths, and macOS/environment constraints.
- Follow [contribution-flow](.agents/skills/contribution-flow/SKILL.md) for branches, commits, PRs, pre-merge squash-rebase, and merge authorization.

## Project Boundaries

- **macOS only**: relies on `AppKit`, `UniformTypeIdentifiers`, `NSWorkspace`, and background-only Launch Services activation (`LSBackgroundOnly = true`).
- **Runtime files**: reads `${XDG_CONFIG_HOME:-~/.config}/rex-opener/config.json`; stores saved original handlers and logs under `~/Library/Application Support/rex-opener/`.
- **Host side effects**: do not run `--register`, `--unregister`, or an unredirected `./build.sh` during automated verification unless explicitly requested, because they mutate user-level macOS default application bindings or overwrite `~/Applications/RexOpener.app`.
