#!/bin/sh
set -e

# Named volumes are created root-owned; fix ownership, then re-run as the unprivileged user.
if [ "$(id -u)" = 0 ]; then
  chown -R bridge:bridge "$HOME"
  exec runuser -u bridge -- "$0" "$@"
fi

# Bridge stores credentials in `pass`; create a passphrase-less GPG key + store on first run.
if [ ! -d "$HOME/.password-store" ]; then
  gpg --batch --passphrase '' --quick-gen-key proton-bridge default default never
  pass init proton-bridge
fi

Xvfb :0 -screen 0 1280x800x24 -nolisten tcp &
sleep 1
# VNC stays on localhost; only noVNC (behind Traefik auth) is reachable.
x11vnc -display :0 -localhost -forever -shared -nopw -quiet &
websockify --web /usr/share/novnc 6080 localhost:5900 &

# Bridge binds IMAP to 127.0.0.1 only (constants.Host); expose it on 1144 for other hosts.
socat TCP-LISTEN:1144,fork,reuseaddr TCP:127.0.0.1:1143 &

exec protonmail-bridge
