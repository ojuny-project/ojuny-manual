# Raven

> Status: experimental. The repository has no stable releases; fixes land on the main branch. The application compatibility table records partial results, and Raven is not guaranteed to run a given program.

## What this covers

Raven runs Windows applications on Linux without a virtual machine. Windows programs are installed with their own installers, the same ones used on a PC, and start directly on the CPU. Raven plays the part of the Windows kernel and its services for processes, threads, files, the registry, windows and input. Graphics go to Wayland and Vulkan, with DXVK and vkd3d-proton for Direct3D.

This page covers requirements, building and provisioning, prefixes and snapshots, ownership layers, file and network controls, command line modes, tested applications, Ojuny template integration and limits.

## Requirements and building

Raven targets Linux on `x86_64` only. The flake declares `x86_64-linux`. Build requirements from the README:

- CMake 3.20 or newer, a C++20 compiler and Python 3.11 or newer.
- MinGW-w64 13 or newer for x86_64 and i686 to build the Windows test programs.
- For installer components: clang, widl, bison and patch.
- Optionally OpenSSL for crypt32 certificate chains, Schannel, HTTPS and CryptoAPI ciphers.
- For desktop applications: Wayland, xkbcommon, pixman, FreeType and Vulkan.
- For the experimental X11 desktop: libxcb with xkb, xfixes and xinput extensions, and xkbcommon-x11.
- For the tested setup, libpng 1.6.59, a CPU build of Skia with Liberation fonts, DXVK and vkd3d-proton. The `scripts/provision-*.py` tools download pinned versions.

A minimal build:

```sh
git clone https://github.com/mirkobrombin/raven.git
cd raven
cmake -S . -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build build -j2
```

Run an installer or program:

```sh
export RAVEN_PREFIX="$HOME/.local/share/raven/my-app"
build/native/raven --run-process --execution=native \
  --timeout-ms=600000 --desktop=wayland setup.exe
```

Console programs and simple windows work from this minimal build. Installers and most desktop programs also need the common controls, shell dialogs and installer services, built for both 64-bit and 32-bit programs. Provision them from the repository before configuring the full build:

```sh
python3 scripts/provision-rtl.py --output components/rtl
python3 scripts/provision-controls.py --output components/controls
python3 scripts/provision-controls.py --arch x86 --output components/controls32
python3 scripts/provision-installer.py --output components/installer
python3 scripts/provision-installer.py --arch x86 --output components/installer32
python3 scripts/provision-graphics.py --destination components/graphics
python3 scripts/provision-roots.py --output components/roots
python3 scripts/provision-text.py --output components/text
```

Then configure CMake with the `RAVEN_RTL_COMPONENT_PATH`, `RAVEN_CONTROLS_COMPONENT_DIR`, `RAVEN_CONTROLS32_COMPONENT_DIR`, `RAVEN_INSTALLER_COMPONENT_DIR`, `RAVEN_INSTALLER32_COMPONENT_DIR`, `RAVEN_DXVK_PE64_DIR`, `RAVEN_DXVK_PE32_DIR`, `RAVEN_VKD3D_PE64_DIR`, `RAVEN_ROOT_CERTIFICATE_DIRECTORY`, `RAVEN_SKIA_SOURCE`, `RAVEN_SKIA_LIBRARY` and `RAVEN_FONT_DIRECTORY` options shown in the README and rebuild. DXVK and vkd3d-proton are only needed for Direct3D programs and games. Microsoft root certificates let installers check the signatures of downloaded packages, such as setups built with WiX Burn and .NET or Visual C++ redistributables.

On an X11 session use `--desktop=x11` in place of `--desktop=wayland`. The X11 desktop is experimental. `-DRAVEN_DESKTOP_WAYLAND=OFF` builds without Wayland support.

The Nix package in `nix/package.nix` builds the full runtime from pinned components, including controls, installer, graphics, SQLite, fonts and Skia, and can optionally build the VST 3 bridge. Its NixOS module exposes `programs.raven.enable`, `package`, `extraPackages`, `extraLibraries` and `fontPackages`, enables hardware graphics by default, and installs Raven into `environment.systemPackages`.

## Prefixes, snapshots and ownership

`RAVEN_PREFIX` is the Windows installation a program sees, with its own `C:` drive and registry. Programs installed in the same prefix see each other, as on one Windows machine. A separate prefix keeps a program apart from others.

Raven snapshots the prefix before every installer. `build/native/raven --restore-prefix` restores the newest snapshot or a named one; `--snapshot-prefix` takes a manual snapshot, and `--list-snapshots` lists them. The ten newest automatic install snapshots are kept. A restore first snapshots the current prefix as `before-restore`.

When an installer ends, what it created belongs to the program it installed. A program that nothing installed is known by its executable and owns the folder it runs from inside the prefix. Each program writes what it owns, and new files where nothing existed, in place for every program to see. Changes anywhere else in the prefix go to a layer only that program sees. `--discard-layer NAME` or the control panel throws the layer away; `--list-apps` prints the program ids.

The user's documents, temporary folders and registry keys Windows reads for every program, such as Run, Uninstall and file types, remain shared.

Raven checks the installer type from the program name and arguments. A program that looks like an installer and was started on its own is snapshotted before it runs and its changes are associated with the installed application. Setting `RAVEN_NO_SNAPSHOT` disables the pre-install snapshot. The internal `RAVEN_INSTALLATION` variable marks programs started by an installer.

## Files, sandbox and control panel

A program sees none of the host's files except the ones handed to it: its own folder, host paths on its command line, and paths chosen in its file dialogs. File dialogs appear under `Z:` at their normal host spelling. A file dialog runs apart from the program and sees the whole computer while the user chooses, then grants the program only the chosen file or folder. Other requests are refused and recorded in the prefix's `sandbox.log`.

The control panel is `control.exe` in the prefix. It manages:

- folders programs may open
- network access for the prefix
- refusals
- snapshots
- Linux programs the prefix may hand files to

Settings live in `sandbox.conf` in the prefix. An exposed Linux program appears to Windows programs as `C:\Program Files\Raven\Host\NAME.exe` and receives only the files the calling program can reach. For each file kind or address you choose a program of the prefix, a Linux program, or to ask.

On kernels with Landlock, Raven also confines itself to the prefix, its own files, system libraries and devices, and granted paths. A helper started before confinement opens paths granted later.

The security policy makes an important distinction: Raven mediates Windows access and uses optional confinement, but Raven is not a general-purpose sandbox. Programs run with the user's permissions, and host files Raven maps into a prefix are reachable on purpose. It is not safe to treat an untrusted Windows program as unable to affect anything the user can affect.

## Command line and environment

Raven's command line starts with one mode:

```text
raven --inspect|--inspect-imports|--inspect-exports|--inspect-delay-imports|--inspect-resources program.exe
raven --map-image|--dump-image program.exe [base-address]
raven --bind-imports program.exe dependency.dll ...
raven --run-entry --execution=native fixture.exe
raven --run-modules --execution=native fixture.exe dependency.dll ...
raven --run-process --execution=native [options] program.exe [dependency.dll ...] [-- guest-argument ...]
```

Process options for `--run-process` include:

- `--timeout-ms=N` or `--timeout-ms=none`. N must be from 1 to 86400000 milliseconds. The default is 5000 milliseconds; `none` allows a long-running plugin or host.
- `--desktop=wayland` or `--desktop=x11`.
- `--stdio=inherit`.
- `--command-line=TEXT`, `--directory=PATH`, `--app-user-model-id=ID`.
- File descriptor handoff options used by nested processes and launchers, including `--environment-fd`, `--suspended-fd`, `--inherit-fd`, `--handle-channel-fd`, `--host-broker-fd`, `--link-fd`, `--diagnostics-fd` and `--exit-code-fd`.
- Sandbox grants carried from a parent process: `--grant-read=PATH`, `--grant-write=PATH` and `--parent-program=NAME`.
- `--elevated` and `--noninteractive`.

Maintenance modes work on the prefix from `RAVEN_PREFIX`:

```sh
raven --snapshot-prefix [label]
raven --restore-prefix [name]
raven --list-snapshots
raven --list-apps
raven --discard-layer NAME
raven --reboot
```

`--reboot` simulates a Windows restart by applying pending file moves and deletions left by installers and running programs registered for the next logon.

Useful environment variables include `RAVEN_PREFIX`, `RAVEN_BACKTRACE` to print a backtrace on uncaught exceptions or faults, `RAVEN_TRACE_FILE=PATH` to write diagnostics to `PATH.<pid>`, `RAVEN_PARALLEL` and `RAVEN_SERIAL` to control parallel guest threads, `RAVEN_PARALLEL_PROGRAM=NAME` to select one program for parallel threads, `RAVEN_NO_SNAPSHOT`, `RAVEN_OPENGL_DIRECTORY` and `RAVEN_TEST_RUNTIME`. The runtime raises its file descriptor limit as far as the hard limit allows and defaults to parallel guest threads when more than one CPU is available.

The usage text notes that complete Windows process initialization is not implemented; working behavior is tracked by the tested application table and tests rather than by that line.

## Tested behavior and applications

The README lists working areas:

- 32-bit and 64-bit programs side by side in one prefix.
- NSIS, Inno Setup and Windows Installer (MSI) packages, with custom actions, rollback and elevation.
- Visual C++ 2005 to 2022 for x86 and x64, alone or together, reinstalled or newer over older.
- .NET Framework 4.8 from the offline installer, with console, WinForms and WPF programs.
- .NET Framework 3.5 enabled from its package as on Windows, with CLR 2.0 programs.
- DirectX June 2010, XNA 4.0 and OpenAL redistributables.
- Direct3D 8, 9 and 11 through DXVK, including 32-bit programs and shader stages, compute, MSAA and deferred contexts.
- Direct3D 12 through vkd3d-proton, including ray tracing.
- Side-by-side assemblies, manifests, WinSxS and activation contexts.

Raven's own system libraries stay in charge even when an installer writes its own `kernel32` or `user32`, while redistributables brought by the installer are the ones that load.

Each tested application is installed into a fresh prefix and scored in 25 percent stages: install, start, main window, and a real automated workflow.

| Application | Install | Start | Main window | Workflow | Score |
| --- | --- | --- | --- | --- | --- |
| Notepad++ 8.7.1 | yes | yes | yes | editing | 100% |
| 7-Zip 24.09 EXE installer | yes | yes | yes | not automated | 75% |
| 7-Zip 24.09 MSI | yes | yes | yes | not automated | 75% |
| Audacity 3.6.4 | yes | yes | yes | not automated | 75% |
| ClassiCube 1.3.8 portable | portable | yes | yes | singleplayer | 75% |
| Minesweeper | portable | yes | yes | gameplay | 75% |
| KeePass 2.57 | yes | yes | no | not automated | 50% |
| VLC 3.0.21 | yes | no | no | not automated | 25% |

KeePass needs the .NET Framework 4.8, which a fresh prefix does not have. The Notepad++ workflow saves a file, closes and reopens it, appends text, uses the clipboard and switches theme. Benchmarks against Wine and Soda are recorded in the repository with software Vulkan on a headless labwc session.

To run the test suite after building:

```sh
ctest --test-dir build --output-on-failure -j1
```

Display tests start a headless labwc under `/run/user/<uid>/raven-labwc-runtime`, or `raven-labwc-gpu` for hardware variants. Set `RAVEN_TEST_RUNTIME` to give concurrent runs separate compositors. Some tests need software Raven cannot redistribute; set `RAVEN_MINESWEEPER`, `RAVEN_NETFX_INSTALLER`, `RAVEN_NETFX35_PACKAGE`, `RAVEN_XNA_INSTALLER` and `RAVEN_REDIST_DIRECTORY` to local copies or those tests are skipped.

## Ojuny template integration

The Ojuny template exposes Raven on the App format compatibility settings page as the Windows application engine dropdown:

- `none` leaves `.exe`, `.msi` and `.bat` unassociated.
- `wine` installs the Wine runtime, shared prefix, winetricks integration, DXVK and VKD3D-Proton and associates the three file types.
- `raven` installs the experimental Raven runtime with its own prefix and the Ojuny launcher wrappers. It requires an `x86_64` host.

With `raven` selected, the template provides:

- `ojuny-raven FILE.exe` and desktop handlers for `.exe`.
- `ojuny-raven-msi FILE.msi` for Windows Installer packages, granting the file directory read access to the runtime.
- `ojuny-raven-bat FILE.bat`, best-effort through `cmd.exe`; interactive scripts need a terminal.
- `ojuny-raven-control` for the Raven control panel.
- Failure reports under `${XDG_STATE_HOME:-$HOME/.local/state}/ojuny/raven`, including the log, Raven revision, hardware, OS, kernel, compositor, selected environment, sandbox refusals, and a survey-mode relaunch button gated by confirmation.
- Optional switches for printing to Linux CUPS queues via a `cups:QUEUE` prefix target, and for building the VST 3 bridge (`raven-vsthost.exe` and `raven-vst.so`) so a Linux host can run Windows VST 3 plugins.

The engine choice does not affect Steam or Proton. Installed Windows programs are exported as menu entries and icons from the prefix. Apply configuration changes with `sudo ojuny rebuild`.

## Limits

- Linux on `x86_64` only. Other architectures and macOS are not targets.
- No stable releases; fixes land on main. Not every Windows program works, and Raven is not guaranteed to run a given program.
- `.bat` handling in the Ojuny template is best-effort, and interactive batch scripts need a terminal.
- Raven is not a general-purpose security sandbox. Programs run with the user's permissions, and host paths mapped into a prefix or granted by the user are reachable. Landlock confinement is kernel-dependent.
- An installer's snapshot and ownership tracking rely on detecting installer-like programs; setting `RAVEN_NO_SNAPSHOT` or starting programs from another program changes that behavior.
- Some tests and application scores require software or redistributables that are not redistributed; those tests skip unless local copies are supplied.
- The Nix package builds a large pinned component set, including cross-compiled Windows components, Skia and graphics libraries. Builds and runtime closures are substantial.
- Raven's default Ojuny switches for CUPS printing and the VST 3 bridge are off; enabling them increases the build.

## Sources

- [Raven README](https://github.com/mirkobrombin/raven#readme)
- [Raven security policy](https://github.com/mirkobrombin/raven/blob/main/.github/SECURITY.md)
- [Packaging guide](https://github.com/mirkobrombin/raven/blob/main/docs/packaging.md)
- [Native CLI entry point](https://github.com/mirkobrombin/raven/blob/main/native/main.cpp)
- [Nix package](https://github.com/mirkobrombin/raven/blob/main/nix/package.nix)
- [NixOS module](https://github.com/mirkobrombin/raven/blob/main/nix/nixos.nix)
- [Raven documentation site](https://useraven.org)
- [Ojuny template App format compatibility settings](https://github.com/ojuny-project/ojuny-template/blob/main/docs/02-settings-menu.md)
