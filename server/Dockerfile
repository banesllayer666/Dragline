# Redline Garage friends server. Build the game first (tools/build.ps1), then from the project folder:
#   docker compose -f server/compose.yml up -d --build
FROM debian:stable-slim
RUN apt-get update && apt-get install -y --no-install-recommends libfontconfig1 ca-certificates \
    && rm -rf /var/lib/apt/lists/* && useradd --create-home --uid 1000 redline
COPY export/server/redline-garage-server.x86_64 /opt/redline-garage-server
RUN chmod +x /opt/redline-garage-server && mkdir -p /home/redline/.local/share/godot && chown -R redline /home/redline
USER redline
EXPOSE 7777
CMD ["/opt/redline-garage-server", "--headless", "--", "--server"]
