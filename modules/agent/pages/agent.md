# Agentic Ojuny

> Status: optional and unverified in this manual. `patch-ojuny-agent` installs two OpenCode agents and the `ojuny-agent-cli` safety CLI. It is off by default, is not in the base image, and has no recorded end-to-end agent session in the repository documentation.

## What this covers

What `ojuny-agent`, `ojuny-assist` and `ojuny-agent-cli` do, how the patch is installed and enabled, the safety boundary around the flake, the read-only and mutating commands, the edit workflow, Git sync and conflict handling, and validation. It does not describe OpenCode itself or every patch in the registry.

## Install and enable

The agents arrive through the `patch-ojuny-agent` registry patch. The base image installs neither the patch nor an agent.

```console
$ ojuny-patches sync
$ ojuny-patches install patch-ojuny-agent
```

Installing copies and stages one Nix module and enables nothing. Open the settings GUI, go to Patches, turn on "Ojuny agent", confirm that the Development patch and its OpenCode agent are enabled, then rebuild with `sudo ojuny rebuild`.

The patch asserts that both of these are true and does not enable them itself:

- `ojuny.patch.development.enable`
- `ojuny.patch.development.agents.opencode.enable`

If either is missing, evaluation fails with the assertion message. `patch-ojuny-agent` depends on `patch-development` in its metadata, so installing it also installs Development first when needed.

To remove the patch:

1. Turn "Ojuny agent" off and rebuild.
2. Run `ojuny-patches remove patch-ojuny-agent`.
3. Rebuild again.

Removing the module while the switch is still on leaves an option without a declaration and fails evaluation.

The settings page exposes these options:

| Option | Default | Meaning |
| --- | --- | --- |
| Allow runtime actions | off | Turn mutating `ojuny` commands into approval-gated commands. `sudo`, rebuilds, activation and package changes stay denied. |
| Open the assistant by default | off | Start the `ojuny-agent` launcher in `ojuny-assist` instead of `ojuny-agent`. |
| Ask for external directories | on | Ask before accessing external directories instead of denying them. |
| Model | `opencode/deepseek-v4.1-flash-free` | OpenCode model used by both agents, as `provider/model`. |
| Build agent prompt | empty | Custom system prompt for the OpenCode build agent. Empty uses the built-in prompt. |
| Plan agent prompt | empty | Custom system prompt for the OpenCode plan agent. Empty uses the built-in prompt. |

The patch installs `ojuny-agent-cli` in the user's home packages with `python3`, `git`, `nixfmt`, `pciutils` and `procps`. The `ojuny-agent` launcher starts OpenCode in the configured flake root with the selected agent and model when the default development agent is OpenCode and this patch is active. It selects `ojuny-assist` when "Open the assistant by default" is on and `ojuny-agent` otherwise.

## The two agents

### `ojuny-agent`

`ojuny-agent` is the maintenance agent. It can:

- Read the flake, the documentation and the `ojuny` CLI.
- Edit or create files inside the Ojuny flake root under path-scoped permissions.
- Propose a settings change with the file, line, old value, new value and validation plan before editing.
- Validate an edit before telling the user to rebuild.
- Show the diff, revert a change, and sync the flake Git through `ojuny-agent-cli`.
- Ask for approval before network clients or mutating runtime commands when those are enabled.
- Resolve merge conflicts with user approval instead of guessing.

It cannot rebuild, activate a generation, use `sudo`, install packages, or change services. It cannot edit generated hardware, account, host or secret files. Runtime mutating `ojuny` commands are denied by default. The "Allow runtime actions" switch turns mutating `ojuny` commands into approval-gated commands, but `sudo`, rebuilds, activation and package changes stay denied.

### `ojuny-assist`

`ojuny-assist` is the read-only explainer. It answers questions about Ojuny, the settings menu, patches, the flake and the `ojuny` CLI. It can read files, use `ojuny-agent-cli` read-only commands, run read-only `ojuny` diagnostics, and use web search or web fetch. It cannot edit, sync, revert, lock, rebuild, or mutate anything. Its shell is read-only, its `edit`, `write` and `patch` permissions are denied, and network clients such as `curl`, `wget`, `nc`, `socat`, `ssh`, `scp` and `rsync` are denied. If the user asks for a change, it explains the exact setting or file and points to `ojuny-agent` or the settings GUI.

Both agents load the flake `AGENTS.md` when it exists. The patch does not create that file. Until it lands, the embedded guide is the source of truth, and `ojuny-agent-cli guide` prints the same guide.

An open OpenCode session keeps its stored agent. The status output includes a hint to switch agents with `/agents`.

## The safety boundary

The boundary is the flake:

- An edit must be a normal file change inside the flake.
- The change can be shown with `git diff` or `ojuny-agent-cli diff`.
- The change can be validated with `ojuny-agent-cli validate`.
- The change can be reverted with Git or with `ojuny-agent-cli revert`.
- The user owns the rebuild.

OpenCode V2 path-scoped permissions enforce the edit boundary. The permission table allows `edit`, `write` and `patch` inside the flake root, denies them for `flake.lock`, and denies these generated files even inside the flake:

- `modules/07-system/00-hardware.nix`
- `modules/facter.json`
- `modules/backend/00-hardware-quirks.nix`
- `modules/01-users/01-user.nix`
- `modules/07-system/00-host.nix`

Read permissions deny `*.env`, `*.env.*`, `*.age`, `*.key` and `*secret*`; `*.env.example` is allowed. Subagents, skills, image generation and the execute tool are denied. External directory access is asked when "Ask for external directories" is on.

The agent never gets unrestricted shell access. The default is ask. Read-only commands are allowed for file inspection, `git status`, `git diff`, `git log`, `git show`, `git branch`, `git remote`, `git rev-parse`, `git ls-files`, `git for-each-ref`, `nix flake metadata`, `nix flake show`, `ojuny-patches list`, `ojuny-patches info`, `ojuny-patches repo list`, read-only `systemctl`, and the read-only `ojuny` and `ojuny-agent-cli` commands. Destructive commands such as `sudo`, `rm`, `mv`, `cp`, interpreters used to write files, shell redirection, package and build commands, `systemctl` mutations, raw Git mutations and patch mutations are denied. The agent CLI is the only path for flake Git mutations. `ojuny-assist` additionally denies all mutating `ojuny` commands and the agent CLI sync, revert and lock commands.

## `ojuny-agent-cli` commands

The CLI is installed with the patch. It is read-only by default. Mutating commands require `--yes`.

Read-only commands:

```console
$ ojuny-agent-cli guide
$ ojuny-agent-cli status
$ ojuny-agent-cli settings list
$ ojuny-agent-cli settings show <page>
$ ojuny-agent-cli patches list
$ ojuny-agent-cli patches show <id>
$ ojuny-agent-cli diagnose
$ ojuny-agent-cli docs
$ ojuny-agent-cli diff
$ ojuny-agent-cli validate
$ ojuny-agent-cli sync --status
$ ojuny-agent-cli sync --dry-run
```

Mutating commands:

```console
$ ojuny-agent-cli --yes sync
$ ojuny-agent-cli --yes sync --continue
$ ojuny-agent-cli --yes sync --abort
$ ojuny-agent-cli --yes revert <path>
$ ojuny-agent-cli --yes revert --all
$ ojuny-agent-cli --yes lock
```

`--dry-run` prints the planned mutation for sync, revert and lock without changing files. `--json` emits the standard `{"schema":1,"command":...,"ok":...,"data":...,"error":...}` envelope.

Mutating commands never accept `--flake`. They always use the configured Ojuny flake, so the CLI cannot be pointed at another repository. The CLI never pushes and never rewrites history. Read-only commands accept `--flake PATH` and `--host NAME`; mutating commands resolve the flake from `OJUNY_FLAKE`, the `flake_path` in nix-settings-gui's config, or the default `~/repos/nix-flake` path, and do not use the current Git root fallback.

What the read-only commands report:

| Command | Behavior |
| --- | --- |
| `status` | Prints flake path, host, NixOS version, generation, failed systemd units, Git branch, upstream, dirty state, ahead and behind counts, configured OpenCode agent names, and installed patches. |
| `settings list` | Lists `@menu` pages found under `modules/`, sorted by category, order and display name. |
| `settings show <page>` | Shows one page's file, metadata and `@option` annotations with the assignment below each one. |
| `patches list` | Lists installed patch modules and their metadata, file, version, dependencies and description. |
| `patches show <id>` | Shows one installed patch's metadata and `@option` annotations. |
| `diagnose` | Runs fixed read-only checks: NixOS version, kernel, failed units, recent boot errors, memory, disk, graphics and `nix flake metadata`. |
| `docs` | Lists the expected guide and documentation paths and marks them present or missing. |
| `diff` | Runs `git status --short`, `git diff --stat` and `git diff` for the flake. |
| `validate` | Runs the validation checks described below. |

## Editing a setting

1. The user asks for a change.
2. The agent locates the page with `ojuny-agent-cli settings show <page>`.
3. The agent reads the module and the governing documents.
4. The agent proposes the file, line, old value, new value and validation plan.
5. The agent applies the edit inside the flake root. Edits inside the flake apply directly under the path-scoped permission; the proposal step is required by the agent prompt.
6. The agent runs `ojuny-agent-cli validate`.
7. If validation fails, the agent fixes the change or reverts it.
8. If validation passes, the agent shows `ojuny-agent-cli diff`.
9. The user rebuilds with `sudo ojuny rebuild`.

The agent does not rebuild. A failed build is recovered through NixOS generation rollback or the boot menu.

OpenCode permission dialogs may offer "Allow once" or "Allow always" for actions that require approval. "Allow always" saves a durable allow rule for that path or action and removes the per-change prompt for later edits.

## Sync and conflicts

`ojuny-agent-cli sync --status` shows the branch, upstream, ahead and behind counts, dirty state, merge state and backup refs under `refs/ojuny-agent/backup/`.

`sync --dry-run` prints the status plus the planned steps:

- `git fetch --prune`
- `git merge --ff-only @{u}` when there are no local commits
- `git merge --no-commit --no-ff @{u}` when there are local commits
- validate after the fast-forward, or before `sync --continue`

A real `sync` requires a clean worktree, an upstream branch and `--yes`. The CLI creates a backup ref, fetches, then fast-forwards when there are no local commits, or prepares a no-commit merge when there are local commits. If there are no conflicts, it validates before `sync --continue` commits. If validation fails after a fast-forward or before a merge is prepared, the command exits 5 and reports the backup ref; a failed merge is aborted. If there are conflicts, it stops and reports the conflicted files with exit 6, leaving the merge in progress.

The agent never guesses a conflict resolution. It explains both sides, proposes a resolution, asks for approval, edits the conflicted files, validates, and then runs `ojuny-agent-cli --yes sync --continue`. `sync --continue` checks that a merge is in progress, that no unresolved conflicts remain and that validation passes, then creates the merge commit. `sync --abort` aborts an in-progress merge. If no merge is in progress it reports that state. `flake.lock` conflicts are resolved deliberately and regenerated with `ojuny-agent-cli --yes lock`.

`revert <path>` only accepts a path inside the flake. Tracked files are restored from `HEAD`; untracked files are deleted. `revert --all` restores tracked changes from `HEAD`; it does not delete unrelated untracked files. `lock` runs `nix flake lock` and then validates the result.

The CLI never pushes and never rewrites history. Push remains a manual Git action.

## Validation

`ojuny-agent-cli validate` runs:

- `git diff --check` for whitespace errors.
- `nix-instantiate --parse` for changed and untracked `.nix` files.
- `nixfmt --check` for changed and untracked `.nix` files.
- `scripts/check-baseline.sh` when present, otherwise `nix flake check --no-build`.
- A host configuration evaluation with `nix eval` for `nixosConfigurations.<host>.config.system.build.toplevel.drvPath`.

The host comes from `--host`, `OJUNY_HOST`, or the current hostname. Validation prints PASS or FAIL per check and exits 5 when any check fails. It does not build the system, switch generations, or change services.

The contributor gate remains `sh scripts/check-baseline.sh`. That script runs `nix flake check --no-build` and then builds the fixture system explicitly, so the flake check stays free of import-from-derivation while the system build keeps its coverage.

## Documentation and AGENTS.md

`ojuny-agent-cli guide` prints the shared guide used by both agent prompts. The agents also load the flake `AGENTS.md` when it exists. `AGENTS.md` is a separate contributor guide and is not created by this patch; `ojuny-agent-cli docs` checks whether it and the other listed documents exist.

## Limits

- The agents require `patch-development` and its OpenCode agent. The patch does not enable Development or OpenCode.
- The patch is optional and is not in the base image. It copies one module, so the CLI and guide are embedded in that module rather than installed as separate files.
- The agents do not replace the settings GUI. Both edit the same modules, and the GUI cannot create options that a module does not declare.
- The agents do not push. Push remains a manual Git action.
- The agents do not rebuild or activate. The user runs the rebuild.
- The agent CLI never accepts `--flake` for mutating commands. Validate and sync always target the configured Ojuny flake.
- Validation checks parse, format, baseline or flake check, and host evaluation. It does not build the system or prove a boot succeeds.
- `ojuny-assist` denies network clients. `ojuny-agent` asks for approval before network clients and allows web search and fetch as read-only tools.
- The permission and prompt behavior is described from the patch source and metadata. No end-to-end OpenCode session, sync conflict or validation run is recorded in the documentation.

## Sources

- [Agent design](https://github.com/ojuny-project/ojuny-template/blob/main/docs/11-agent.md)
- [patch-ojuny-agent module and embedded CLI](https://github.com/ojuny-project/ojuny-patches/blob/main/modules/patches/patch-ojuny-agent.nix)
- [patch-ojuny-agent metadata](https://github.com/ojuny-project/ojuny-patches/blob/main/patch-ojuny-agent/metadata.md)
- [patch-development module](https://github.com/ojuny-project/ojuny-template/blob/main/modules/patches/patch-development.nix)
- [ojuny-patches documentation](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/patches.md)
- [ojuny CLI user guide](https://github.com/ojuny-project/ojuny-cli/blob/main/docs/user.md)
