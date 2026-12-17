# Putting the friends server on your own server

For an **ARM64** Linux server with systemd and no glibc, such as a phone or board running postmarketOS or Alpine. On an Intel/AMD server use the Linux file or Docker instead: see [online.md](online.md).

The server is Godot's official ARM program plus a 3 MB game pack. It runs in a small sandbox (`bwrap`) as your normal user and starts by itself with the server.

**You need:** SSH to the server, `bwrap` (`sudo apk add bubblewrap`), and a folder with the Debian ARM64 C library (`ld-linux-aarch64.so.1`, `libc.so.6`, `libm.so.6`...). Another game server on the machine, such as BeamMP, often already has one in its `lib` folder.

## 1. Copy the game pack, then connect

On your PC, in the project folder. The pack is made by `tools/build.ps1`, together with the Windows game:

```
ssh YOUR_USER@YOUR_SERVER "mkdir -p redline-garage/lib .config/systemd/user"
scp export/RedlineGarage-0.13.2-server.pck YOUR_USER@YOUR_SERVER:redline-garage/game.pck
ssh YOUR_USER@YOUR_SERVER
```

Everything in steps 2 to 6 is typed on the server.

## 2. Download the files

```
cd ~/redline-garage
RAW=https://raw.githubusercontent.com/banesllayer666/Dragline/main/server/arm64
wget -O godot.zip https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.arm64.zip
wget -O run.sh $RAW/run.sh
wget -O ~/.config/systemd/user/redline-garage.service $RAW/redline-garage.service
wget -O 65_redline.nft $RAW/65_redline.nft
```

Check that Godot arrived whole. It must say `OK`; if not, download it again.

```
echo "0d9b5588338eec74d190e0b48f2c5667a67dbfc6571be2ef1372a1363fdda8eb  godot.zip" | sha256sum -c
```

Unpack Godot and copy the C library:

```
unzip godot.zip && mv Godot_v4.8-stable_linux.arm64 godot && chmod +x godot && rm godot.zip
cp -a YOUR_GLIBC_FOLDER/. lib/
```

## 3. Choose the group key

The group key is the password your friends type in the game. This makes a random one, saves it where only you can read it, and shows it:

```
(umask 077; echo "RG_KEY=$(head -c 12 /dev/urandom | base64 | tr -d '+/=')" > server.env)
cat server.env
```

To choose your own, edit `server.env`. Use only letters and numbers.

## 4. Try it once

```
(set -a; . ./server.env; sh run.sh)
```

You should see `Redline Garage friends server rg-0.13 listening on port 7777`. Stop it with **Ctrl+C**. Don't go on until this works.

## 5. Start it for good

```
systemctl --user daemon-reload
systemctl --user enable --now redline-garage
sudo loginctl enable-linger $USER
systemctl --user status redline-garage
```

`status` should say `active (running)`. "Linger" makes it start with the machine, even when nobody is signed in.

## 6. Open the port

This opens port 7777 to your home Wi-Fi network and to Tailscale only, not to the internet:

```
sudo cp 65_redline.nft /etc/nftables.d/
sudo nft -f /etc/nftables.d/65_redline.nft
```

If your network devices have other names (see `ip link`), change `wlan*` in the file first.

## 7. Connect from the game

Garage → **FRIENDS** → type the address, your name and the group key → **Connect**.

| Where you are | Address |
|---|---|
| Same home network | the server's home address, e.g. `192.168.1.20:7777` |
| Anywhere else | the server's Tailscale address, e.g. `100.x.y.z:7777` |

**For friends outside your home:** they install Tailscale, and you share the server with them from the Tailscale admin page (**Machines** → the server → **Share**). Sharing a machine can also let them reach its other open services, so limit shared users to port 7777 in **Access controls** if that matters to you.

Send your friends three things: `export/RedlineGarage-0.13.2-windows.zip`, the address, and the group key. Send the key privately.

## Looking after it

| To | Type |
|---|---|
| See what it's doing | `journalctl --user -u redline-garage -n 50` |
| Restart | `systemctl --user restart redline-garage` |
| Stop, and not start again | `systemctl --user disable --now redline-garage` |
| Back up the ladder | `cp -a ~/redline-garage/data ~/redline-garage-backup` |

**New game version:** build it, copy the new pack over `game.pck` (the `scp` line in step 1) and restart. Everyone must update at the same time, because the server refuses other versions. The ladder is kept. If the game moved to a newer Godot, replace `godot` too.

**Remove it:** stop it as above, then delete `~/redline-garage` (this deletes the ladder), `~/.config/systemd/user/redline-garage.service` and `/etc/nftables.d/65_redline.nft`. The port closes at the next restart of the server.

## If something goes wrong

| You see | Do |
|---|---|
| `missing: .../lib/ld-linux-aarch64.so.1` | The C library wasn't copied: repeat the `cp` in step 2. |
| `set RG_KEY (the group key)` | `server.env` is missing or empty: step 3. |
| `Can't listen on port 7777` | Something else uses the port, or the server is already running: stop it first. |
| The game can't connect | Check `status` (step 5), then the port (step 6), then that Tailscale is on at both ends. |
| `Wrong group key` | The key in the game must match `server.env` exactly. |
| `Version mismatch` | The game and the server are different versions: update the older one. |

## The browser version

`tools/build.ps1` puts the game as a web page in `export/web` (it needs `web_nothreads_release.zip` from Godot's export templates). Copy that folder to your web server as `/redline/play/`. Any address works, with or without https. Its files are named after the version, so a browser never mixes two.

Players choose a name and get a recovery code; their career is kept on the server, and they race friends without the group key. That is done by a small Node service, `server/players` (run `npm install` there once). It needs the group key, so run it with the friends server's settings:

```
[Service]
WorkingDirectory=%h/redline-players
EnvironmentFile=%h/redline-garage/server.env
Environment=PORT=8425 ADMIN_PORT=8426 DATA_DIR=%h/redline-players/data FRIENDS=127.0.0.1:7777
ExecStart=/usr/bin/node server.mjs
Restart=on-failure
```

In a Caddyfile, where no login is asked:

```
handle /redline/api/* {
	reverse_proxy 127.0.0.1:8425
}
handle /redline/net {
	reverse_proxy 127.0.0.1:8425
}
redir /redline /redline/
handle_path /redline/* {
	root * /srv/www/redline
	file_server
}
```

The service also has a page for you on port 8426: every player with their code, where they are in their career, a new code for someone who lost theirs, an earlier career brought back, and removing a player. It has no login of its own, so it must stay behind one:

```
redir /redline-admin /redline-admin/
handle_path /redline-admin/* {
	reverse_proxy 127.0.0.1:8426
}
```

`node players.mjs` does the most needed of that on the command line. Windows players can race there too: the address is `wss://YOUR_SERVER/redline/net` and their own code goes where the group key is asked. Anyone with the link can play, so keep the number of players in mind: 32 at once.
