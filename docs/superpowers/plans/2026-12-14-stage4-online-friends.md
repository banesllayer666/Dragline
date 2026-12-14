# Stage 4 — Online Friends Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Friends race each other online (heads-up, bracket, 8-wide, up to 8 racers, AI fills empty slots) through a headless Godot server that any player can also host from the game.

**Architecture:** Pure logic first: `NetProtocol` (JSON messages, car snapshot), `NetRace` (one client's view of an online race: own car + AI lanes simulated locally, remote cars from snapshots), `Lobby` + `NetRoom` (server: players, rooms, event flow, tree, results) — all unit-tested without sockets and end-to-end through a loopback harness. Thin transport (`NetServer` over `TCPServer`+`WebSocketPeer`, `NetClient` over `WebSocketPeer`) with one localhost socket test. A `Net` autoload keeps the connection across scenes; the garage gets a FRIENDS tab and the race scene an online mode.

**Tech Stack:** Godot 4.8, GDScript, GUT 9.6.1, WebSocket (Godot `WebSocketPeer`).

**Spec:** `docs/superpowers/specs/2026-12-14-redline-garage-design.md` §14, and `docs/superpowers/specs/2026-12-14-multicar-addendum.md` ("Stage 4 — online friends").

## Global Constraints

- All tests headless: `powershell -NoProfile -File tools/run_tests.ps1 [-Select file.gd]`; suite must stay green (182 at start).
- Determinism: sim at 120 Hz (`DT := 1.0 / 120.0`), seeded `RandomNumberGenerator` only.
- Protocol: one JSON object per WebSocket text frame, type in key `"t"`. `NetProtocol.VERSION := "rg-0.4"`.
- Default port 7777. Name 1–16 chars after `strip_edges()`, unique (case-insensitive). Max 32 players, 8 per room.
- Timings (seconds): `AI_READY_S 3.0`, `ARM_TIMEOUT_S 10.0` (= `MultiRace.ARM_TIMEOUT_S`), `STAGE_TIMEOUT_S 60.0`, `RESULT_TIMEOUT_S 40.0` (after the tree), `NEXT_TIMEOUT_S 20.0`, snapshot every 6 ticks (20 Hz).
- AI driver seed for lane k of a race: `race_seed * 8 + k` (same on server and clients). Tree delay: server's seeded `randf_range(DragRun.TREE_DELAY_MIN_S, DragRun.TREE_DELAY_MAX_S)`.
- JSON can't carry INF: a lane that didn't finish sends `"dnf": true` and no times.
- Commits as `banesllayer666 <40865113+banesllayer666@users.noreply.github.com>` (repo-local config), message ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

### Messages

| t | direction | fields |
|---|---|---|
| `hello` | c→s | `name`, `key`, `version` |
| `welcome` | s→c | `id` (int) |
| `error` | s→c | `msg` |
| `lobby` | s→c | `players: [{id, name, room}]`, `rooms: [{id, host, format, size, members: [id], started}]` |
| `set_car` | c→s | `car` (spec dict) |
| `create_room` | c→s | `format` ("heads_up"/"bracket"/"wide"), `size` (2–8) |
| `join_room` / `leave_room` / `start_room` | c→s | `room` (join only) |
| `race` | s→c | `race_id`, `label`, `seed`, `lanes: [{name, peer (0 = AI), profile ("" for humans), car}]` |
| `staged` | c→s | `race_id` |
| `tree` | s→c | `race_id`, `delay_s`, `out: [lane]` |
| `state` | c→s / s→c | `race_id`, `s` (snapshot); s→c adds `lane` |
| `result` | c→s | `race_id`, `rt`, `et`, `mph`, `red_light`, `foul_s`, `dnf`, `reason` |
| `results` | s→c | `race_id`, `label`, `rows: [{place, name, text}]`, `status` ("next"/"out"/"watch"/"done"), `champion`, `standings: [String]` |
| `next` | c→s | — |

## Review Focus

- A racer disconnecting mid-race or between races: the event must keep going (their lane loses), never hang. → tests in Task 5.
- A racer who never stages (AFK): the tree must still start (`STAGE_TIMEOUT_S`). → Task 5.
- Garbage from the network (bad JSON, wrong types, unknown `t`, messages for an old `race_id`, results with impossible numbers): ignored or "Bad result", never a crash. → Tasks 1, 4, 5.
- A second `race` arriving while the client still shows results: the race scene starts the new race. → Task 9.
- Host leaves the room: host passes on; empty room is removed. → Task 4.

---

### Task 1: NetProtocol

**Files:** Create `src/net/net_protocol.gd`; Test `tests/unit/test_net_protocol.gd`

**Interfaces — Produces:**
- `class_name NetProtocol extends RefCounted`; `const VERSION := "rg-0.4"`, `const DEFAULT_PORT := 7777`
- `static func encode(msg: Dictionary) -> String`
- `static func decode(text: String) -> Dictionary` — `{}` unless valid JSON object with String `"t"`
- `static func spec_to_dict(spec: CarSpec) -> Dictionary` — every exported CarSpec field; packed arrays as plain number arrays (torque curve as `[[rpm, nm], ...]`)
- `static func spec_from_dict(d) -> CarSpec` — `null` on missing/mistyped field, non-ascending or empty torque curve, no gears, mass ≤ 0, tyre radius ≤ 0
- `static func check_result(d: Dictionary) -> String` — `""` if plausible, else reason: when not dnf and not red_light, needs `0 <= rt <= 10`, `2.0 <= et <= 60.0`, `0 < mph <= 400`

- [ ] Step 1: tests — `test_encode_decode_roundtrip`, `test_decode_rejects_garbage` (`"nope"`, `"[1]"`, `"{}"`, `'{"t": 3}'` → `{}`), `test_spec_roundtrip_reproduces_run` (stock spec → dict → JSON → dict → spec; `BotDriver.run_quarter` ET identical to the original's), `test_spec_from_dict_rejects_bad` (missing key, string mass, empty curve, descending curve, empty gears → null), `test_check_result` (good run ""; et 1.0 → non-empty; dnf with no times ""; mph 900 → non-empty).
- [ ] Step 2: run `-Select test_net_protocol.gd` → FAIL (no class).
- [ ] Step 3: implement.
- [ ] Step 4: run → PASS; commit "Add network protocol and car snapshot".

### Task 2: Shared AI lane simulation, network entrants, HUD lanes

**Files:** Modify `src/race/ai_driver.gd`, `src/race/race_event.gd`, `src/race/hud.gd`, `src/race/race.gd`; Test `tests/unit/test_ai_driver.gd`, `tests/unit/test_race_event.gd`

**Interfaces — Produces:**
- `static func AiDriver.simulate(specs: Array[CarSpec], profiles: Array[AiProfile], race_seed: int, tree_type: ChristmasTree.TreeType) -> MultiRace` — finished race; driver k seeded `race_seed * 8 + k`; `RaceEvent.simulate_ai_only_race` uses it (same results as before for the same seed).
- `static func RaceEvent.net_entrant(name: String, peer: int, spec: CarSpec) -> Dictionary` → `{"name", "is_human": true, "peer", "spec", "profile": null, "build": null}`
- `func RaceEvent.entrant_spec(i: int) -> CarSpec` — `spec` if present, else `build.to_spec()`.
- `RaceEvent.race_seed() -> int` = `seed * 1000 + races_run()` (used for every race, AI-only or not).
- `Hud.lanes: Array[DragRun]` replaces `Hud.race` (race.gd sets `hud.lanes = race.lanes` or `[]`).

- [ ] Step 1: tests — `test_simulate_matches_event_ai_race` (two AI profiles, `AiDriver.simulate` order == `simulate_ai_only_race` order for the same seed), `test_net_entrant_spec_used` (`entrant_spec` returns the given spec object), `test_bracket_of_net_entrants_runs_ai_pairs` (2 net entrants + 2 AI: `pending_human_race()` returns a race containing a net entrant).
- [ ] Step 2: run → FAIL. Step 3: implement (hud: `current_place()` reads `lanes`). Step 4: full suite green; commit "Share AI race simulation; network entrants".

### Task 3: NetRace and RemoteRun (client race model)

**Files:** Create `src/net/remote_run.gd`, `src/net/net_race.gd`; Test `tests/unit/test_net_race.gd`

**Interfaces — Consumes:** Task 1 `spec_from_dict`, Task 2 seeding. **Produces:**
- `class_name RemoteRun extends DragRun`: `func apply(s: Dictionary)` (keys `f` front_m, `v` speed, `w` wheel speed, `sp` wheelspin, `n` nos, `p` phase int); `step()` extrapolates `front_m += car.speed_mps * dt` when phase is RUNNING or FINISHED, slowing by 8 m/s² once FINISHED.
- `class_name NetRace extends RefCounted`:
  - `_init(def: Dictionary, my_peer: int)`; `var race_id: int`, `label: String`, `lanes: Array[DragRun]`, `names: Array[String]`, `my_lane: int` (-1 = watching), `tree: ChristmasTree`, `time_s`, `results: Dictionary` (the `results` message once received)
  - `func step(my_input: RunInput, dt: float) -> void` — own lane with `my_input`, AI lanes with `AiDriver(profile, seed*8+k)`, remote lanes extrapolate; AI/own lanes STAGED after the tree are armed then.
  - `func take_outgoing() -> Array[Dictionary]` — messages to send since last call: `staged` once (own lane `is_ready_to_arm()`), `state` every 6 ticks while racing, `result` once own lane FINISHED.
  - `func on_tree(delay_s: float, out: Array) -> void` — tree at `time_s + delay_s`; arms STAGED local lanes; own lane in `out` or still STAGING → `disqualify("Didn't stage")`.
  - `func on_state(lane: int, s: Dictionary) -> void` (ignored for local lanes); `func forfeit() -> void`
  - `func result_payload() -> Dictionary` (fields of `result`; `dnf` → no times)

- [ ] Step 1: tests — `test_lanes_built_from_def` (me + AI + remote: types RemoteRun for remote, my_lane right, spectator → -1), `test_staged_sent_once`, `test_tree_arms_and_bot_finishes` (BotDriver-like input: staged → `on_tree(0.8, [])` → finished, `result` sent once with et ~13.1 for stock), `test_not_staged_at_tree_is_out`, `test_forfeit_sends_dnf`, `test_remote_lane_follows_snapshots` (apply f=10,v=20,p=RUNNING; step 0.1 s → front ≈ 12), `test_state_every_6_ticks`, `test_ai_lane_matches_server_sim` (AI lane ET equals `AiDriver.simulate` ET within 0.01 s).
- [ ] Step 2 FAIL → Step 3 implement → Step 4 PASS; commit "Add client-side online race model".

### Task 4: Lobby (players, auth, rooms)

**Files:** Create `src/net/lobby.gd`, `src/net/net_room.gd` (room membership only in this task); Test `tests/unit/test_lobby.gd`

**Interfaces — Produces:**
- `class_name Lobby extends RefCounted`: `_init(group_key: String)`; `var outbox: Array[Dictionary]` (`{"to": peer, "msg": {...}}`); `var kick: Array[int]` (peers the transport must close); `func handle(peer: int, msg: Dictionary)`, `func peer_left(peer: int)`, `func tick(dt: float)`; `players: Dictionary` peer → `{name, room, car: CarSpec}`; `rooms: Dictionary` id → NetRoom.
- Before `hello` only `hello` is accepted. Bad key → `error "Wrong group key"` + kick; version mismatch → `error "Version mismatch: server rg-0.4, you <v>"` + kick; name taken/invalid → error + kick; > 32 players → "Server full" + kick. Success → `welcome {id}` then `lobby` broadcast.
- `class_name NetRoom extends RefCounted`: `id, host, format, size, members: Array[int], started`.
- `create_room` (leaves any current room; heads_up forces size 2; size clamped 2–8), `join_room` (refused if full/started: `error`), `leave_room`, disconnect = leave; host leaving passes host to the next member; empty room removed. Every change → `lobby` broadcast to all.

- [ ] Step 1: tests — `test_hello_welcomes_and_broadcasts`, `test_wrong_key_kicked`, `test_version_mismatch_kicked`, `test_duplicate_name_kicked`, `test_messages_before_hello_ignored`, `test_create_join_leave`, `test_host_passes_on_and_empty_room_removed`, `test_join_full_or_started_refused`, `test_garbage_ignored` (unknown `t`, wrong field types → no crash, no outbox).
- [ ] Step 2 FAIL → Step 3 → Step 4 PASS; commit "Add friends lobby: players and rooms".

### Task 5: Room event flow and loopback end-to-end

**Files:** Modify `src/net/net_room.gd`, `src/net/lobby.gd`; Test `tests/unit/test_net_room.gd`, `tests/helpers/loopback.gd`

**Interfaces — Consumes:** Tasks 1–4. **Produces:**
- `NetRoom.start(lobby: Lobby)` (host only, via `start_room`; needs ≥1 member): builds `RaceEvent` (humans by join order as `net_entrant` with their `set_car` spec, stock spec if none; then AI strongest-first to `size`); sends `race`; one race at a time.
- Server race state: ready set, first-ready time (AI lanes count at `AI_READY_S`), tree when all connected racers ready / `ARM_TIMEOUT_S` after first ready / `STAGE_TIMEOUT_S` after race sent; AI lanes simulated with `AiDriver.simulate` on the lanes' specs (seed `event.race_seed()`); results collected until all live racers reported or `RESULT_TIMEOUT_S` after the tree; missing → DNF "No result", disconnected → "Disconnected", `check_result` failure → "Bad result". Ranked with `RaceRules.rank_entries`, reported to the event, `results` sent per member with their status; next race after all connected members sent `next` or `NEXT_TIMEOUT_S`. Event over → final `results` with `status "done"`, room `started = false`.
- Messages with a stale `race_id` are ignored. `state` is relayed to the other members with `lane`.
- `tests/helpers/loopback.gd` (`class_name Loopback`): a Lobby plus N fake clients (`NetRace` driven by a bot), passing messages each tick; `run_until(cond: Callable, max_s: float)`.

- [ ] Step 1: tests — `test_two_friends_heads_up` (both bots finish; results ranks the quicker car first; both get `status "done"`), `test_one_friend_vs_ai_fill_bracket` (size 4 → 3 AI added; event runs to a champion), `test_three_friends_wide` (8 lanes, 5 AI; one race; standings 8 lines), `test_afk_racer_tree_still_starts` (one bot never stages → tree by 60 s, that lane "Didn't stage"), `test_disconnect_mid_race_loses` , `test_disconnect_between_races_event_continues`, `test_bad_result_marked`, `test_stale_race_id_ignored`, `test_next_waits_for_all_or_timeout`.
- [ ] Step 2 FAIL → Step 3 → Step 4 PASS; commit "Run online events: tree, results, next race".

### Task 6: Socket transport and headless server

**Files:** Create `src/net/net_server.gd`, `src/net/net_client.gd`, `src/net/server_main.gd`, `tools/run_server.ps1`; Test `tests/unit/test_net_transport.gd`

**Interfaces — Produces:**
- `class_name NetServer extends RefCounted`: `_init(lobby: Lobby)`; `func listen(port: int, bind := "*") -> Error`; `func poll(dt: float)` (accept, read frames → `NetProtocol.decode` → `lobby.handle`, `lobby.tick(dt)`, flush outbox, close `kick` peers after flushing, detect closed → `peer_left`); `func stop()`; `func peer_count() -> int`.
- `class_name NetClient extends RefCounted`: `func connect_to(url: String) -> Error`; `func poll() -> Array[Dictionary]` (decoded messages received); `func send(msg: Dictionary)`; `func is_open() -> bool`; `func close()`; `var closed := false` once the socket closed.
- `server_main.gd extends SceneTree`: args after `--`: `--port N`, `--key K` (default port 7777; key required, else prints usage and quits 2); polls each `_process`.

- [ ] Step 1: tests (localhost, port 47000 + random offset, poll loop with `OS.delay_msec(2)` up to 3 s): `test_two_clients_hello_and_lobby`, `test_wrong_key_closed`, `test_state_relayed_between_clients` (both in a room; after `start_room` both get `race`), `test_client_disconnect_detected`.
- [ ] Step 2 FAIL → Step 3 → Step 4 PASS; also run `godot --headless --path . -s res://src/net/server_main.gd` with no key → exit code 2. Commit "Add WebSocket server and client".

### Task 7: Net autoload (client session)

**Files:** Create `src/net/net.gd`; Modify `project.godot` (autoload `Net="*res://src/net/net.gd"`); Test `tests/unit/test_net_session.gd`

**Interfaces — Produces (autoload `Net`):**
- `enum State { OFFLINE, CONNECTING, ONLINE }`; `var state`, `my_id`, `players: Array`, `rooms: Array`, `last_error: String`, `settings := {"address": "127.0.0.1:7777", "name": "", "key": ""}`, `settings_path := "user://net.json"`.
- `func connect_to_server(address: String, name: String, key: String) -> void`; `func host(port: int, name: String, key: String) -> Error` (embedded `NetServer` + connect to 127.0.0.1); `func disconnect_from_server()`.
- `func send(msg: Dictionary)` → `transport` Callable (default: client send); tests replace `transport`.
- `func receive(msg: Dictionary)` — handles `welcome`/`lobby`/`error` and queues race messages (`race`, `tree`, `state`, `results`); `race` also sets `pending_race`.
- `func my_room() -> Dictionary` (from `rooms`), `func take_race_messages() -> Array[Dictionary]`, `var pending_race := {}`.
- On `welcome`, sends `set_car` with `Session.build.to_spec()`. `_process` polls client/server and feeds `receive`.
- `func save_settings()` / `func load_settings()` (JSON; bad file → defaults).

- [ ] Step 1: tests — `test_welcome_sets_id_and_sends_car`, `test_lobby_updates_lists_and_my_room`, `test_race_messages_queued`, `test_error_kept`, `test_settings_roundtrip_and_bad_file`, `test_host_and_connect_locally` (real `host()` on a test port; poll until ONLINE and `players.size() == 1`; disconnect).
- [ ] Step 2 FAIL → Step 3 → Step 4 PASS; commit "Add Net autoload".

### Task 8: Garage FRIENDS tab

**Files:** Modify `src/garage/garage.gd`; Test `tests/unit/test_friends_tab.gd`

**Interfaces — Produces:** tab `"friends"` (TABS gains it); API `friends_connect(address, name, key)`, `friends_host(port, name, key)`, `friends_disconnect()`, `create_room(format: String, size: int)`, `join_room(id: int)`, `leave_room()`, `start_room()`, `friends_lines() -> Array[String]` (status, players, rooms, my room). Garage `_process`: when `Net.pending_race` is not empty → `Session.event = null`, save build, `scene_changer.call(RACE_SCENE)`. Mouse-clickable widgets: address/name/key LineEdits, Connect, Host, Disconnect, format OptionButton, size SpinBox, Create, per-room Join buttons, Leave, Start.

- [ ] Step 1: tests (Net.transport captured) — `test_friends_tab_exists`, `test_create_room_sends_message` (`{"t":"create_room","format":"bracket","size":4}`), `test_join_leave_start_send`, `test_lines_show_players_and_rooms` (after `Net.receive(lobby)`), `test_race_message_switches_to_race_scene`, `test_settings_saved_on_connect`.
- [ ] Step 2 FAIL → Step 3 → Step 4 PASS; commit "Add FRIENDS tab to the garage".

### Task 9: Race scene online mode

**Files:** Modify `src/race/race.gd`; Test `tests/unit/test_online_race_scene.gd`

**Interfaces — Consumes:** `Net.pending_race`, `Net.take_race_messages()`, `Net.send`, `NetRace`. **Produces:** `race.is_online_mode()` (true when `Net.pending_race` or a `net_race` is active); `var net_race: NetRace`; online R = forfeit while racing, `next` after results; T disabled; G garage (stays in room). `_physics_process` drains messages: `race` → new NetRace (also while results shown), `tree` → `on_tree`, `state` → `on_state`, `results` → panel (`rows` lines, footer by `status`: next "R - next race", out "Out! R - watch the rest", watch "R - next race", done "Champion: X   G - garage"). Sends `take_outgoing()` each tick. Spectators: `my_lane == -1`, camera follows the leader, HUD shows the leader's lane.

- [ ] Step 1: tests — `test_online_race_builds_lanes` (def with me + AI + remote → 3 lane views, names), `test_staged_and_result_sent` (override input to stage, push `tree`, run to finish → `staged` then `result` captured), `test_results_footer_by_status`, `test_r_forfeits_then_sends_next`, `test_new_race_replaces_results`, `test_spectator_follows_leader`.
- [ ] Step 2 FAIL → Step 3 → Step 4 PASS; full suite green; commit "Race scene online mode".

### Task 10: Docs

**Files:** Create `docs/online.md` (how to run the server, host from the game, what friends need: same build version, address, key; Tailscale note); Modify `README.md` if present (link).
- [ ] Commit "Document online play".
