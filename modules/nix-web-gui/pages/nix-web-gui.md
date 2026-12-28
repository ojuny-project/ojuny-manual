# nix-web-gui

> Status: implemented end to end for the main workflow, with partial desktop-parity areas. Applies to nix-web-gui 0.1.0. Authentication, worker isolation, editing, saving, flake and Git flows, Secure Boot actions, terminal and LSP are implemented; some dedicated desktop-equivalent editors, streaming details, and release packaging work remain incomplete.

## What this covers

What nix-web-gui is, how to enable it through the Ojuny template, how browser sign-in and the settings workflow work, the service options and defaults, the theme and minimal variant, the security model, and the documented limits.

## Purpose and structure

nix-web-gui is a browser frontend over the same comment-driven settings engine as the GTK settings window. It scans `@menu` and `@option` annotations, renders controls, stages edits, and writes the same Nix literals through the same engine. Settings writes, validation, diffing, flake inputs, Git actions, previews, authoring, and Secure Boot handling are shared with the desktop path.

The repository is split into:

- `engine/`: reusable Rust library for scanning, model, metadata, values, edits, Git, flake operations, authoring, previews, catalogs, theme, and settings sessions. It pins `nix-settings-gui` to a fixed revision.
- `server/`: HTTP server, PAM authentication, browser sessions, CSRF, SSE, CLI, and static frontend serving.
- `frontend/packages/ui/`: reusable Svelte control renderer and theme provider without auth, routing, or RPC.
- `frontend/packages/app/`: the nix-web-gui browser application.

The engine, server, and UI boundaries are checked by `checks.boundaries`.

## Enable through the Ojuny template

Enable `services.nix-web-gui` in the Ojuny template configuration, then rebuild:

```sh
sudo ojuny rebuild
```

Example:

```nix
services.nix-web-gui = {
  enable = true;
  listenAddress = "127.0.0.1";
  port = 8787;
  allowedGroups = [ "wheel" ];
  flakePath = "/home/den/repos/nixos-configs/dendrite";
  startupPage = "Theme";
};
```

The service listens on `127.0.0.1:8787` by default and allows members of `wheel`. Sign in with a device account through PAM. When `services.nix-web-gui` is present, nix-connect reads `enable` and `port` and advertises them so its GTK client can open the panel.

The module creates `security.pam.services.system-auth` and points `security.pam.services.nix-web-gui` at it for auth, account, password, and session. It writes the active base16 scheme name to `/etc/nix-web-gui/theme`, starts the web service as root, and starts the terminal daemon when `terminald.enable` is true.

For a local demo without PAM or root, run the demo app from the source flake:

```sh
nix run github:ojuny-project/nix-web-gui#demo -- --flake /path/to/flake
```

Demo mode uses the in-process engine, binds only to loopback, and accepts any username with password `demo`. Production uses the root PAM parent and per-user workers. The server also has `serve`, `popout`, and `worker` subcommands; `popout` is a local launcher that still requires PAM login.

## Sign-in and sessions

Sign-in posts a username and password to `POST /api/login`. The root parent runs PAM authentication and account management against `services.nix-web-gui.pamService` (default `nix-web-gui`). After PAM succeeds, the service checks `allowedGroups`:

- The default is `[ "wheel" ]`.
- An empty list allows every account PAM accepts.
- The module assertion requires a non-empty list before a non-loopback listener address.

Five failures within five minutes lock the username for five minutes and return HTTP 429 with the remaining wait. A successful login clears the failure history. Sessions use 32 random bytes for the session ID and CSRF token, live for `sessionTtlSeconds` (default 43200), and are capped at `maxSessions` (default 16); the session with the earliest expiry is evicted first. A five-minute task purges expired sessions and stale workers.

The cookie is `nix_web_gui_session`, HttpOnly, SameSite=Strict, Path=/, and gets `Secure` when `--secure-cookie` is set or the request reports `X-Forwarded-Proto: https`. Login, logout, and RPC check that an `Origin` header matches `Host`; a missing Origin is allowed for CLI clients and requests without Origin are still gated by CSRF where applicable. Mutating RPC calls send the per-session CSRF token in `X-CSRF-Token`.

The service writes structured audit records for successful and failed logins, throttled logins, logout, and each RPC call with the account, method, and error status. Worker stderr goes to the systemd journal.

## Root parent and per-user workers

The systemd service runs a small root parent. It handles PAM, login, cookies, CSRF, session limits, security headers, SSE, worker spawning, and the fixed Secure Boot setup, rebuild, and reboot actions. Its listener is loopback by default.

On the first non-system RPC for a browser session, the parent spawns a worker using the same binary with the `worker` subcommand. The worker runs with the account's uid, primary gid, supplementary groups, `HOME`, `USER`, `LOGNAME`, `XDG_CONFIG_HOME`, and `XDG_STATE_HOME`. It owns the scan, staged values, file writes, Git, live apply, rebuild command handling, Secure Boot status and configuration writes, and ordinary engine calls. The account must be able to read and write the flake directory; cross-user reads and writes are rejected by Unix permissions, not only by application checks.

Logout, session expiry, killing a worker, or the parent closing the worker's stdin ends the worker. `job.cancel` terminates the worker and drops its entry, so the next RPC starts a fresh worker. The root parent never scans or writes an arbitrary configuration file. It answers `system.ping` and `system.capabilities`, and runs only the fixed Secure Boot actions after re-authenticating the signed-in account's device password through PAM.

Development `--dev-auth` mode uses an in-process engine in the parent instead. It has no worker process and cannot cancel jobs.

## Browser workflow

### Open a flake and scan

After login, the shell opens the flake from `--flake` (`flakePath`), then the parent's shared `~/.config/nix-settings-gui/config.json` `flake_path` (with the fallback `/etc/ojuny/flake-path`), then the `nix-web-gui.root` browser `localStorage` key. Opening a flake scans the annotated menus and remembers the path in the signed-in account's worker config and recent list. If `auto_git_sync` is enabled, the shell tries `git.pull` first and reports a failure without blocking the open.

The sidebar lists Flake Inputs, Git, and menus grouped by `@menu category`, sorted by category and order. Menu icons render when declared. A `.nix` file without an `@menu` block is not shown. Hidden menus appear after enabling **Show hidden**.

### Navigate and filter

Global search filters options by path, label, and description and lists up to 40 matching controls. Selecting a result switches to that menu, scrolls the control into view, and highlights it briefly.

The **System only** checkbox and host selector appear when the scan returns hosts. Enabling it rescans with the selected `nixosConfigurations` host, filtering menus through the scan import graph and preselecting the current hostname when present. Controls marked `advanced` collect in a collapsed Advanced section. Hidden controls are separate and follow the Show hidden toggle. `visibleWhen` gates hide controls and their staged edits are skipped on save. Imported-from origins are shown.

### Edit, stage, save, and apply

Edits are staged in memory. A control change updates the page value, marks the path dirty, and schedules `control.setTyped` after 250 ms; the engine serializes the typed value to canonical Nix and stores a staged edit. Nothing in an ordinary control is written until **Save**. Composite row actions and media uploads or deletes write immediately and require a clean staged state.

Available actions include:

- **Diff** calls `edits.preview` and shows one block per staged edit without writing.
- **Discard** confirms when dirty, clears staged edits, rescans, and reloads.
- **Reset** restores a single dirty control.
- **Save** builds the edit list while skipping readonly controls, controls whose `visibleWhen` gate does not hold, and controls under disabled features; validates package expressions with nixd when available; validates users widgets; rejects a save when a target file changed on disk after the scan; and writes all files or none. It then clears staging and rescans.
- **Save & rebuild** saves and opens the configured rebuild command in the interactive Terminal page. The command default is `ojuny rebuild`; it is stored as `rebuild_command` in the shared config. Run the rebuild with `sudo ojuny rebuild`; the terminal lets sudo prompt normally. A failed save blocks the rebuild.
- Live apply runs a record's `applyCommand` in the flake root when `live_apply` is enabled. The client serializes apply calls in one queue and keeps the latest value per path. The command receives the plain value, not the Nix literal.
- With `auto_git_sync`, a clean save can commit and push after saving when the branch state is current.

Package validation uses nixd when available; missing nixd infrastructure does not block a save, but real diagnostics do. Metadata (`page.describe`) uses local scanner metadata by default so pages open without waiting on nixd. `NIX_WEB_GUI_METADATA=1` enables the nixd and eval fallback, which can block a worker for minutes on a large flake; `NIX_WEB_GUI_SKIP_METADATA=1` forces local metadata.

### Authoring, files, and Git

- **Add file** creates a file from `file.templates` or built-in `raw`, `nixos`, or `home` templates, writes it, reloads, and returns a reminder when `flake.nix` exists without `import-tree`.
- **Add option** inserts an annotated option; **Insert snippet** applies a snippet dialog.
- **Edit file** opens the current menu file in CodeMirror with Nix mode, line numbers, search, undo, and bracket matching. Save calls `file.write` and rescans. Formatting runs `nixfmt` with a parse check. `/api/lsp` starts one `nixd` per editor socket as the signed-in account and kills it when the socket closes.
- **Flake Inputs** lists inputs, flags missing inputs with a Declare all action, supports per-input check and update with streamed lines and cancel, nixpkgs refresh, and add, edit, and delete.
- **Git** shows status, working-tree diff, pull, push, commit, and sync. Opening can pull automatically and saving can commit and push when configured.
- **Settings** opens the shared config panel for config and flake path, recent paths, and flake path editing.

### Widgets and composite editors

Implemented controls cover switch, dropdown, radio, spin, slider, text, multiline, path (text field without a path picker), color, package and packages, plain list, module list, submodule children, theme, facter, font, icon theme, cursor theme, table, wallpaper, file, and structured composite rows.

- Tables with declared columns show hidden rows, row labels, locked keys, static first cells, bool cells, dropdown cells, icon and image thumbnails with upload, move up and down, copy, and delete. `@table-item` metadata is preserved. Unknown columns are not rendered but their values are written back unchanged.
- Composite rows cover users, keybinds, monitors, docker, menu, bar, dock, horizontal submodule, grid configuration, and structured list sections. Add, remove, rename, and list move are refused while staged edits exist. Rename is offered for users, keybinds, monitors, docker, menu, and grid configuration. A `submodule` row can be removed but not added or renamed; a `horizontal-submodule` row can be added and removed but not renamed.
- Users rows validate unique valid account names, positive UIDs, `pkgs.*` shells, and at least one normal sudo account with a password. The password action generates a yescrypt or SHA-512 hash and stages it into `hashedPassword`. Changes follow `home-manager.users` when that block exists.
- Keybind rows support configurable `bindFields`, `bindFieldTypes`, `bindPreview`, `bindSort`, `bindKeyField`, previews, and comma-separated list fields.
- Monitors render on a draggable `xPos`/`yPos` canvas with output detection, primary marker, transform preview, and `disabledFeatures` filtering.
- Grid cards use a placement canvas with `col`, `row`, `w`, and `h`, drag and resize, `gridRegistry` add choices, catalog sizes, and profile columns.
- Bar and dock sections use tiles, `@widget-preset` presets, enable switches, preset picker, drag reorder, and selected-tile settings. Menu and plugin rows use row cards; plugins list the DMS registry and render `plugins.settings` QML as schema-driven controls with missing-field creation.
- Wallpaper and file media pickers list, preview, upload, and delete files. Wallpapers with `presetSource` list generated presets from `presetOption` plus a Default preset. Uploads and deletes are staged with `git add`.
- Secure Boot shows firmware mode, setup mode, key bundle, keys, Lanzaboote state, signed and unsigned files, Windows, BitLocker, ESP space, warnings, and stage details. Actions create or migrate keys, enroll with Microsoft and firmware-builtin options, write the Lanzaboote block into the owning module, rebuild, and reboot with confirmation. Setup, rebuild, and reboot run in the root parent and require the device password through PAM. Firmware steps such as entering Setup Mode and enabling Secure Boot remain manual; the Lanzaboote flake input is added from Flake Inputs.
- Server modules shows global enable, repository enable and priority, duplicate policy, grouped catalogue, source and rendered preview tabs, installed pages with reinstall and remove, and uses the fixed manifest and CLI defaults in the session worker. A missing CLI shows a warning and disables actions.
- Terminal opens a PTY-backed interactive login shell through the interactive Terminal page with xterm.js, run as the signed-in account through `terminald`.

## Options and defaults

| Option | Default | Meaning |
| --- | --- | --- |
| `services.nix-web-gui.enable` | `false` | Enable the web service |
| `package` | built from `withOjunyWidgets` | Binary and static assets |
| `withOjunyWidgets` | `true` | Select the default package or the minimal package |
| `listenAddress` | `"127.0.0.1"` | HTTP listener address |
| `port` | `8787` | HTTP listener port |
| `openFirewall` | `false` | Open the port when the address is not `127.0.0.1` |
| `allowRemote` | `false` | Permit a non-loopback listener address |
| `allowedGroups` | `[ "wheel" ]` | Device groups allowed to sign in; empty allows every PAM-accepted account |
| `pamService` | `"nix-web-gui"` | PAM service used for device account login |
| `flakePath` | `null` | Initial flake or configuration directory offered to browsers |
| `startupPage` | `null` | Regex for the first menu selected after a flake opens |
| `theme` | stylix base16 scheme name, else `ojuny.style.palette`, else `"tokyo-night-storm"` | Active base16 scheme name |
| `themeFile` | `/etc/nix-web-gui/theme` | File the server reads for the active theme name |
| `sessionTtlSeconds` | `43200` | Browser session lifetime |
| `maxSessions` | `16` | Maximum live browser sessions; oldest evicted first |
| `secureCookie` | `false` | Always set the Secure cookie flag |
| `terminald.enable` | `true` | Run the persistent terminal daemon |
| `terminald.package` | flake terminald package | Terminal daemon package |
| `terminald.socket` | `/run/nix-web-gui-terminald.sock` | Daemon Unix socket |
| `terminald.group` | `nix-web-gui` | Group owning the daemon socket |
| `terminald.idleSeconds` | `3600` | Time a detached terminal session is kept |

The module asserts that a non-loopback `listenAddress` requires `allowRemote = true` and a non-empty `allowedGroups`. Firewall rules are added only when `openFirewall` is true and the address is not `127.0.0.1`. The service starts as root with `NoNewPrivileges = false` because worker spawning calls `setgroups`, `setgid`, and `setuid`, and the fixed Secure Boot actions run in the parent.

## PAM and inherited authentication

`security.pam.services.system-auth` is declared by the module and included from `nix-web-gui` for auth, account, password, and session. It is an ordinary NixOS PAM service name holding the shared stack. Default `pam_unix` authentication, account expiry, and password rules apply. If the operator configures them on `system-auth`, faillock lines, MFA modules, LDAP, and Kerberos join the stack and apply to web logins. The repository's VM test covers successful login, wrong password, group allowlist rejection, cross-user denial, worker RPC, save, failed save, and expired account. MFA, faillock, LDAP, and Kerberos need external provisioning and are inherited but not provisioned by this repository.

## Theme

The browser follows the device base16 scheme. The NixOS module chooses `services.nix-web-gui.theme` from stylix when enabled, otherwise `config.ojuny.style.palette`, otherwise `tokyo-night-storm`, writes the name to `/etc/nix-web-gui/theme`, and the server exposes it at `/api/theme`. The `ojuny-theme` module can instead project `ojuny.style.palette` (using `ojuny.accessibility.highContrastPalette` when high contrast is enabled) through a default assignment. The browser UI resolves the scheme from the same base16 collection as the Ojuny site and applies CSS variables. A theme file change arrives over SSE as `theme.changed` without a reload. There is no per-user persisted theme selector; parity notes record that.

## Variants

`packages.default` includes the Ojuny widgets. `packages.nix-web-gui-minimal` builds with `--no-default-features --features pam` and the frontend with `VITE_OJUNY_WIDGETS=0`. `services.nix-web-gui.withOjunyWidgets = false` selects the minimal package.

In the minimal UI, descendants of Ojuny records for `menu`, `plugins`, `bar`, `dock`, `grid-configuration`, and `docker` are filtered out and replaced with the notice that the Ojuny widget is not available in the minimal build. The Docker environment editor and plugin settings editor are replaced at build time by stubs and do not ship in the minimal bundle. Other capabilities, including users, keybinds, monitors, nested submodules, mounts, flake inputs, Git, and terminal, remain available. `system.capabilities` reports `ojunyWidgets: false`.

## Implementation status and partial areas

Implemented end to end includes PAM login, sessions, worker isolation, scan, search, host filter, staged editing, save, diff, discard, reset, live apply, Save & rebuild, add file, add option, snippet insertion, CodeMirror editor with formatting and LSP, flake inputs and checks, Git page, media picker and uploads, composite cards, monitors, grid canvas, wallpaper presets, users validation, keybind previews and sorting, Secure Boot panel and privileged actions, server modules panel, terminal PTY, theme SSE, and both package variants.

Incomplete or partial areas recorded by the repository:

- Dedicated desktop-equivalent menu, bar, dock, grid, and plugin editors beyond the row cards and canvases; some provider assistance, field grouping, and catalog detail remain incomplete relative to the GTK window.
- Streaming and cancellation. Progress events exist for scan, save, apply, Secure Boot rebuild, and update checks, and cancel terminates the session worker and starts a fresh one. In-process dev mode cannot cancel. Rebuild opens in the interactive Terminal page instead of streaming into a panel. The README still lists line-level streaming for some operations as incomplete.
- Secure Boot is marked partial in the parity table: firmware setup and enabling stay manual, the Lanzaboote input is added separately, and privileged actions need the device password. The browser rebuild path uses the interactive terminal, while CLI `rebuild.run` still accepts an optional password for `sudo -S`.
- Tables without declared columns fall back to a raw textarea that the serializer rejects. Columns not declared in `columns` are not rendered.
- The repository's release manifest for prebuilt binaries is undecided; there is no published binary release schema in this tree.

## Limits

- The scanner binds an `@option` comment to the next assignment in the same plain attribute set. An annotation inside `lib.mkMerge`, a list literal, `map`, `forEach`, `lib.optionalAttrs`, or a `lib.mkIf` body is ignored. Keep annotated assignments in a plain attribute set or use a front-module and backend-module split. This is a deliberate module-shape rule, not a scanner defect to patch.
- The GUI edits the value span of an existing assignment. Dynamic attribute names are not addressable, a value wrapped in a function call is not rewritten, and creating a new option requires the authoring action.
- Custom widgets own their data. `facter` reads `profileCatalog` and falls back to a built-in catalog. `docker` reads and writes its container set. Neither resolves an arbitrary Nix expression.
- The engine confines edits to the configured root and refuses `/nix/store`. Media directories must remain inside the module and configuration root.
- The browser rebuild path never collects a password; it runs the configured command in the terminal where sudo prompts. Apply runs in the user's worker and follows that account's sudo policy. There is no general root helper and no arbitrary root command.
- TLS is out of scope for the local-only design. A reverse proxy that terminates HTTPS is the operator's responsibility; preserve the Host header, pass `X-Forwarded-Proto`, and disable buffering for the SSE stream.
- Smooth remote operation over a WAN depends on proxy timeout and cookie settings; the service is intended for loopback use or a hardened TLS reverse proxy.
- In-process dev mode has no worker isolation, no cancellation, and uses the shared demo password. It is only for local development.
- The module shape limitation also applies to any Ojuny settings page annotations; the fix is the module shape, not scanner changes.
- Some UI feedback is limited to progress lines; cancelling a streaming job kills the worker and loses the open settings session, requiring a reopen.

## Security

- Root parent handles authentication and fixed privileged actions only; workspace scanning, file writes, Git, and apply happen in the signed-in user's worker with that user's Unix credentials.
- Cross-user reads and writes are rejected by Unix permissions. The engine's path confinement is a second check.
- Login throttle is five failures in five minutes with a five-minute lockout. Messages do not reveal whether a username exists.
- Sessions are random 32-byte identifiers stored server-side, capped at 16 with oldest-first eviction, and purged after expiry. Cookies are HttpOnly, SameSite=Strict, Path=/, with Secure set from forwarded HTTPS or configuration.
- `POST /api/login`, `POST /api/logout`, and `POST /api/rpc` reject a mismatched or null Origin. Mutating RPC needs the session CSRF token.
- Every response carries a strict Content Security Policy and headers including `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Permissions-Policy`, and `Cross-Origin-Opener-Policy: same-origin`.
- Uploads are limited to 32 MiB, must be one plain filename with no directory separators or hidden name, must use an accepted extension, and must stay inside the widget's media directory. Uploads and deletes are staged with `git add`.
- Secure Boot setup, rebuild, and reboot run in the root parent only with the signed-in account's device password re-verified through PAM. The browser cannot supply command text; commands are built by the engine from live state.
- The terminal daemon runs as root, owns a mode-0660 socket in the configured group, and drops to the authenticated account's uid, gid, groups, HOME, and XDG environment for each shell. Shell sessions are keyed by account plus a per-tab browser key and survive web server restarts in a 1 MiB ring buffer until closed or idle for `terminald.idleSeconds`.
- `/api/terminal` and `/api/lsp` require a valid session cookie and allowed Origin. `nixd` runs as the signed-in account per editor socket and is killed when the socket closes.
- Account groups are read from the device account at login, and admin rights require an allowed group. All authenticated users share one flake list; there is no per-user flake ownership.

## Sources

- [nix-web-gui repository](https://github.com/ojuny-project/nix-web-gui)
- Repository documents: `README.md`, `docs/parity.md`, `docs/security.md`, `docs/usage.md`, `docs/deployment.md`, `docs/limitations.md`, `docs/architecture.md`
- Source: `modules/nixos.nix`, `modules/ojuny-theme.nix`, `engine/`, `server/`, `frontend/`
