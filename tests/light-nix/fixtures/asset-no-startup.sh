#!/bin/sh
set -eu
[ "${1:-}" = "--extract" ] || exit 1
mkdir -p dat/nix/store/aaaa-app/bin
printf '#!/bin/sh\nexit 0\n' > dat/nix/store/aaaa-app/bin/app
: > env
printf '#!/bin/sh\nexit 0\n' > run
chmod +x run dat/nix/store/aaaa-app/bin/app
