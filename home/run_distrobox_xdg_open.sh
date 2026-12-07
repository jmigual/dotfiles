#!/usr/bin/env sh
# Distrobox only, needs sudo. 99_distrobox_dbus.fish sets the bus to /run/host/..., and
# distrobox-host-exec adds /run/host again, so the default xdg-open link fails.
set -eu
[ -f /run/.containerenv ] && [ -x /usr/bin/distrobox-host-exec ] || exit 0

target=/usr/local/bin/xdg-open
wrapper=$(mktemp)
trap 'rm -f "$wrapper"' EXIT
cat > "$wrapper" <<'EOF'
#!/bin/sh
# Strip the /run/host bus prefix from 99_distrobox_dbus.fish; distrobox-host-exec adds its own.
case "${DBUS_SESSION_BUS_ADDRESS:-}" in
unix:path=/run/host/*) export DBUS_SESSION_BUS_ADDRESS="unix:path=${DBUS_SESSION_BUS_ADDRESS#unix:path=/run/host}" ;;
esac
exec /usr/bin/distrobox-host-exec xdg-open "$@"
EOF

[ ! -L "$target" ] && cmp -s "$wrapper" "$target" && exit 0
sudo install -D -m 755 "$wrapper" "$target"
