# Playing online with friends

Friends only need the game: send them `export/RedlineGarage-<version>-windows.zip`. It isn't signed, so Windows may say "Windows protected your PC" the first time: **More info**, then **Run anyway**.

Everyone needs **the same build** of the game (the server refuses other versions, so live races are fair), the **server address** and the **group key** you agreed on.

## Quick start: one of you hosts from the game

1. Garage → **FRIENDS** tab.
2. Type an address with the port you want (e.g. `0.0.0.0:7777`, only the port matters for hosting), your name and a group key, then press **Host here**. You are now the server and already joined.
3. Friends type *your* address (LAN IP, Tailscale IP or tunnel name) with the same port, their name and the same key, and press **Connect**.

**Don't forward this port on your router.** What goes over it isn't encrypted, so anyone on the way could read the group key or change who won a bet. Use Tailscale, or a tunnel with a `wss://` address. Play for stakes only with people you trust: every player's own PC reports its time.

Your PC must accept incoming TCP connections on that port (Windows will ask to allow Godot through the firewall the first time).

## Running the server on its own

**ARM server (baneserver, a phone, a Raspberry Pi-like board):** follow [deploy-server.md](deploy-server.md). The Linux file and the Docker setup below are for 64-bit Intel/AMD only.

Build it with `powershell -NoProfile -File tools/build.ps1`. That makes the Windows game for your friends one Linux file, `export/server/redline-garage-server.x86_64` (64-bit Intel/AMD), and a server pack for ARM. Run the Linux file on the server:

```
RG_KEY=<group key> ./redline-garage-server.x86_64 --headless -- --server --port 7777
```

Or with Docker: put `RG_KEY=<group key>` and `RG_BIND=<the server's Tailscale address>` in `server/.env` and run `docker compose -f server/compose.yml up -d --build` from the project folder. The ladder and stake results are kept in the `ladder` volume.

From the project folder on Windows: `powershell -NoProfile -File tools/run_server.ps1 -Key <group key> [-Port 7777]`.

One TCP port; it speaks WebSocket, so it works on a LAN, over Tailscale, or behind a tunnel. Everyone's game and the server must be the same version.

**How friends reach baneserver is still open.** Recommended: Tailscale (everyone joins the same tailnet, connect to baneserver's Tailscale name — nothing exposed to the internet).

## Racing

- **Create room:** pick heads-up, bracket or 8-wide and how many racers (2–8). Friends press **Join room #n**. The host presses **Start**; empty places are filled with AI drivers, strongest first.
- Every race is shown to everyone in the room: racers race, the others watch. AI-only bracket races are decided instantly.
- The tree starts when every racer is staged (or 10 s after the first is ready, or 60 s at most); anyone not staged then is out.
- Each player's car is simulated on their own PC and their result is sent to the server, so ping doesn't change who wins.
- **R** during a race forfeits; after the results **R** says you're ready for the next race (it starts when everyone is, or after 20 s). **G** goes back to the garage — the next race brings you back.
- Leaving or disconnecting loses the race in progress; the event carries on without you.

## Ladder and ghosts

Every complete quarter-mile you drive while connected counts for the **friends ladder** (your best per class: Street, Sport, Open by power to weight). Press a row in the FRIENDS tab to race that run as a ghost. Your own best runs are kept on your PC: RACE tab, **Race your best run**, also offline. The server keeps the ladder in its user folder (`hall_server.json`, or `hall.json` when someone hosts from their game), and the results of stakes beside it in `hall_server_stakes`.

## Today's run

Everybody drives the same car on the same strip in the same weather, given by the date (in world time). It is on the title screen and on the office computer, and works without a server. While you are connected, your best of three tries goes to the **server's board of the day**, and the ghost just ahead of you comes back to race. The server only takes runs in the car of the day whose samples fit their time, at most three a day for a name, and keeps seven days (`hall_server_days.json` beside the ladder). A server without this board says nothing, and the page then says that it only shows your own times.

In test drives **Race against** puts a ghost beside you too: your best run, or the one just quicker than your best.

## Bets and pink slips between friends

Pick a stake next to **Create room** (heads-up only, both players in a career). Each of you sees the other's car and its value and presses **Accept**; then the host can start. The room also says how often cars break down there: that is the host's setting, and it counts for both. The car goes with the best and the newest ten passes of its notebook. Real career money and cars change hands. Leaving or losing the connection during the race loses; if you missed the result, connect to the same server again and it tells you. If the server crashed, or stood still and cut one of you off, the stake is called off. Until it is settled your car can't be changed, sold or raced.
