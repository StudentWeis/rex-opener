# rex-opener

A lightweight macOS Launch Services bridge that routes `Cmd + Click` `file://` links from [Rex](https://www.superlogical.com/rex) to your own opener script (such as Neovim inside the active Rex tab), while transparently forwarding opens from any other app (e.g. Finder) back to their original macOS default applications.

## How It Works

Rex delegates `Cmd + Click` on `file://` links directly to macOS Launch Services. `RexOpener.app` runs as a background-only (`LSBackgroundOnly = true`) macOS handler:

1. **Before registering**, `--register` records each file type's existing default app in `~/Library/Application Support/rex-opener/original-handlers.json`.
2. **When triggered**, it checks `NSWorkspace.shared.frontmostApplication?.bundleIdentifier`:
   - If the frontmost app is **Rex** (`com.superlogical.rex`), it invokes the configured `command` with the clicked path (converting `#L42` / `#L42C5` fragments into `path:42` / `path:42:5`).
   - Otherwise, it forwards the file to the saved original default app.

## Build & Install

Requires macOS with Xcode Command Line Tools (`swiftc`).

```sh
./build.sh
```

This builds `build/RexOpener.app` and installs it to `~/Applications/RexOpener.app`.

## Configure

Create `~/.config/rex-opener/config.json`:

```json
{
  "rexBundleID": "com.superlogical.rex",
  "command": ["/path/to/your/opener", "argument"],
  "env": {},
  "logEnabled": true
}
```

`RexOpener` appends the target path (or `path:line[:col]`) as the final argument to `command`.

## Register / Unregister File Extensions

```sh
# Bind .md and .py to RexOpener (saving original handlers first)
~/Applications/RexOpener.app/Contents/MacOS/RexOpener --register md py

# Restore all original macOS default handlers
~/Applications/RexOpener.app/Contents/MacOS/RexOpener --unregister
```

Logs are written to `~/Library/Application Support/rex-opener/rex-opener.log`.
