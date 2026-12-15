#!/bin/sh
# Starts the friends server on an ARM64 Linux without glibc (Alpine, postmarketOS). See docs/deploy-server.md.
# Everything it needs is next to this script: lib/ (glibc), godot, game.pck, data/ (the ladder).
# The sandbox shows the server only those, so Godot can't pick up the system's musl libraries.
APP=$(cd "$(dirname "$0")" && pwd)
for f in lib/ld-linux-aarch64.so.1 godot game.pck; do
	[ -e "$APP/$f" ] || { echo "missing: $APP/$f" >&2; exit 2; }
done
[ -n "$RG_KEY" ] || { echo "set RG_KEY (the group key)" >&2; exit 2; }
mkdir -p "$APP/data"
exec bwrap --unshare-all --share-net --die-with-parent --new-session \
	--ro-bind "$APP/lib" /app/lib \
	--ro-bind "$APP/godot" /app/godot \
	--ro-bind "$APP/game.pck" /app/game.pck \
	--bind "$APP/data" /data \
	--proc /proc --dev /dev --tmpfs /tmp \
	--setenv HOME /data --setenv XDG_DATA_HOME /data --chdir /data \
	/app/lib/ld-linux-aarch64.so.1 --library-path /app/lib \
	/app/godot --headless --main-pack /app/game.pck -- --server --port "${RG_PORT:-7777}"
