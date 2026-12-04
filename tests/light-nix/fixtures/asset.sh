#!/bin/sh
set -eu
[ "${1:-}" = "--extract" ] || exit 1
mkdir -p dat/nix/store/aaaa-app/bin dat/nix/store/aaaa-app/share/doc
printf '#!/bin/sh\nexit 0\n' > dat/nix/store/aaaa-app/bin/app
printf 'exec /nix/store/aaaa-app/bin/app "$@"\n' > dat/nix/store/aaaa-app-startup
printf 'probe\n' > dat/nix/store/aaaa-app/share/doc/probe.txt
: > env
printf '#!/bin/sh\nprintf "%%s\\n" "$@" >> "${RUN_LOG:-/tmp/ojuny-run.log}"\n' > run
chmod +x run dat/nix/store/aaaa-app/bin/app
