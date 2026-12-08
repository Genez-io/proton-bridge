# Bridge GUI on a virtual display, exposed over noVNC on :6080.
FROM debian:bookworm-slim

ARG BRIDGE_VERSION=3.27.2

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl \
      xvfb x11vnc novnc websockify pass gnupg socat \
      libxkbcommon0 libxkbcommon-x11-0 libxcb-icccm4 libxcb-keysyms1 libxcb-shape0 \
      libxcb-xkb1 libxcb-image0 libxcb-render-util0 libxcb-randr0 libxcb-xinerama0 \
      libxcb-cursor0 libegl1 libgl1 libfontconfig1 libdbus-1-3 fonts-dejavu-core \
 && curl -fsSL -o /tmp/bridge.deb \
      "https://proton.me/download/bridge/protonmail-bridge_${BRIDGE_VERSION}-1_amd64.deb" \
 && apt-get install -y --no-install-recommends /tmp/bridge.deb \
 && rm -rf /tmp/bridge.deb /var/lib/apt/lists/*

RUN useradd -m -d /home/bridge bridge
COPY entrypoint.sh /entrypoint.sh

ENV HOME=/home/bridge DISPLAY=:0 QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1
VOLUME /home/bridge
EXPOSE 6080 1144

ENTRYPOINT ["/entrypoint.sh"]
