# Iteration log (Asteroid Rush)

## 2026-11-24: Run 1, first playable version
- Lobby station, main menu (PLAY / HANGAR), client-side flight through procedural asteroid rows with acceleration, mouse or WASD steering and banking, near-miss combos, crystals, shields, 5 zones (Asteroid Belt, Ice Field, Debris Field, Nebula, Inferno) with fog colours, results screen, server-validated rewards, 5 ships (Scout free → Nova 150k), saving, leaderstats.
- Tested: lint + build only. Studio wasn't running and the Studio MCP connection was down, so it hasn't been played yet.

## 2026-11-24: Run 2, first real playtest + boost, power-ups, crash explosion
- **Playtested** (the user played it too: best 1,299 m): flight, near-miss popups, crash → results → server payout all work.
- **Fixed:** asteroids were almost black on black → brighter lighting (Ambient 0.55, Brightness 2, exposure +0.3) and lighter Rock-material asteroids. Rocks spawned on the start position (one run died after 0.3s) → 120-stud clear launch zone.
- **User request:** the ship now **explodes** on a crash: pieces tumble away spinning, a neon fireball grows and fades with a bright flash and smoke, the camera shakes and pulls back (screenshot).
- **New:** BOOST (hold left mouse / Space: 1.5x speed, 1.5x distance credits, wider FOV); power-ups every ~25 rows after 300 m: 🧲 Magnet (crystals pulled from 30 studs), 🫧 Bubble (smash through rocks), ✖2 Double credits, 8s each, shown in the HUD; bonus credits reported with the run (server cap still applies).

## 2026-11-24: Run 3, modes + endless asteroid field (user requests)
- **Modes** (menu selector): 🌙 ZEN (speed x0.65, accel x0.5, rocks x0.7, credits x0.5), 🚀 CLASSIC, 💀 HARDCORE (speed x1.35, accel x1.6, rocks x1.25, credits x2). Best distance per mode (`profile.bests`, attributes `Best_<mode>`); server validates distance against ship top speed x mode x boost (the boost was missing from the cap before). Tested: Hardcore run started at 132 km/s, 213 m paid 16 credits (x2); results show the mode.
- **No more invisible walls:** the field is endless in every direction. Space is cut into 60x60x30 cells; cells around and ahead of the ship are filled from a per-cell seed and cleared when left behind / far to the side. Mouse now sets the drift direction (dead zone in the centre) instead of a target inside a box. Tested: drifted to x=95 (old wall at 55) with 275 rocks around the ship, ~2,000 rocks total at 60 FPS (first try was 3,700 → cut cells and view distance); screenshot.
- **Fixes:** stats line overlapped the title; UI frames named (Menu/Hangar/Hud/Results) for tests.
- **Note:** saving doesn't work in this unsaved place (Studio API access off): progress resets each playtest until the place is published with API access on.

## 2026-11-24: Run 4, upgrades, daily missions, rock shapes, slow-mo crash (user requests)
- **Upgrades** (⬆ UPGRADES on the menu): Power-up Duration (+1s/level, 5), Magnet Range (+8 studs/level, 5), Extra Shield (+1/run, 2), Head Start (+400 m/level, 3); price = base × (level+1). Server cap allows the head start distance.
- **Daily missions** (panel on the menu): 3 per UTC day from a pool of 7 (fly 1,500/3,000 m, 25 crystals, x8 combo, 5 runs, 3 power-ups, 800 m in Hardcore), progressed at run end, paid automatically. Verified while the user played: two missions completed in one Hardcore run (1,513 m, x19 combo) and paid out.
- **DEV +50k** button (Studio only) since saving is off in the unpublished place.
- **User requests:** rocks now come as round boulders, tumbling blocks, flat slabs and lumpy clusters; 30% rotate in place (only near the ship). Crash plays in **slow motion** (0.3x, ~6.7s): the part the rock hit blows off first (tested: the Nose was 12.6 studs away while the rest was intact), then the whole ship explodes 0.45s (crash time) later; **Space / tap skips** (tested: skipped at 4.3s). Screenshots of both.
- Not visually checked yet: the Upgrades window and missions panel layout (the user was playing).

## 2026-11-24: Run 5, cinematic crash camera + shattering asteroid (user requests)
- **Slow-motion camera:** cuts to a side view on the side away from the rock, slightly behind, then orbits the wreck (0.5 rad per crash-second) while pulling back, FOV 60, fading shake; rocks between the camera and the wreck fade out (LocalTransparencyModifier). First version sat on the rock's side (the rock filled the screen), the second ended up behind the ship on head-on hits; now always a side view (screenshot).
- **The asteroid explodes too:** the rock that hit you breaks into 9 tumbling chunks (animated in slow motion with the ship pieces) with a dust burst; the original rock is removed. Tested: 9 chunks present 1s after impact.

## 2026-11-24: Run 6, popular-game UI style, ship shapes, 3D hangar, sounds
- **Verified from run 4:** menu + daily missions panel and the Upgrades window (levels, prices, buying) look right.
- **UI restyle (user: "police" = fonts, and UI like popular Roblox games):** Luckiest Guy for titles/numbers/buttons, Fredoka One for text, thick dark outlines on all text, glossy gradient buttons with dark borders that bounce on hover and squish on click, panels with gradient + bright coloured border. Done centrally in `Ui.luau`. Fixed: fading labels left their outline visible ("Label" ghost), dark text on the selected mode, the in-world sign doubling the title (removed).
- **Ships:** each has its own silhouette (Scout classic, Dart long and slim, Viper forward-swept with twin fins, Phantom flat stealth delta with neon stripes, Nova heavy cruiser with side pods and 3 engines). Hangar cards show a large spinning 3D preview (ViewportFrame). Screenshot.
- **Sounds:** looping engine hum whose pitch rises with speed and boost, whoosh on near misses (higher with the combo), pop on crystals, chime on power-ups, deep explosion in the slow-mo crash. All 5 ids preload Success.

## 2026-11-24: Run 7, comets, bonus rings, engine trails
- **Self-review:** runs 2-6 each shipped several tested systems; keep the batch method.
- **Comets** (after 600 m): fiery neon rocks with particle tails drifting sideways across the field at 18-38 studs/s (only moved when within 500 studs ahead), regular collisions/near misses.
- **Bonus rings** (after 200 m): 12-segment neon rings; fly through the middle for +25 credits and a 1.5s speed burst (counts as boost). Density trimmed after the first test (34 rings in range → ~2/3).
- **Engine trails** (cosmetic, Upgrades window): Stock, Fire 3k, Ice 3k, Toxic 6k, Gold 15k, Rainbow 40k; gradient particle trail behind the engine; buttons show the gradient, equipped one has a white border. Server buys/equips (`profile.trails`, `trail`).
- **Tested:** bought + equipped Rainbow (DEV credits), trails row screenshot; a run had 34 rings and 9 comets in range, rings visible in the screenshot. Not yet seen: the rainbow trail in flight, a ring pass.

## 2026-11-24: Run 8, player levels + daily login streak
- **Levels/XP:** each run gives XP = distance/10 + crystals×2 + best combo×3; XP to next level = 100 × level^1.4; reaching level L pays L×150 credits. Menu shows "⭐ LEVEL N" with an XP bar; results show "+XP" and "LEVEL UP!" (+ toast). Saved (`profile.level`, `xp`).
- **Daily login streak:** claimed automatically on the first check of a new UTC day: 200, 400, 600, 900, 1,300, 1,800, 3,000 (day 7), resets after a missed day. Popup with 7 tiles (today highlighted, past days ✓) and a CLAIM button.
- **Tested:** popup appeared ~5s after joining with day 1 highlighted, credits 0 → 200 (screenshot); level badge + XP bar on the menu; a 292 m run gave +29 XP (results line and attribute 29/100). Not yet seen: an actual level-up.

## 2026-11-24: Run 9, revive / second chance
- **Change:** after the slow-mo crash a "CONTINUE?" panel offers one revive per run for 200 + 20% of the distance in credits, with a 5s countdown bar (YES / NO; greyed when you can't afford it). YES: server charges it (`Revive`, once per run), the wreck is cleared, a new ship is built in place, rocks within 120 studs ahead / 48 sideways are removed, 2.5s invulnerability with a blinking ship, combo reset, flying resumes (the per-frame `step` is now a named function so it can be rebound). NO / timeout → results as before.
- **Tested:** offer appeared after a crash (◆237 at 185 m, screenshot). First YES test arrived after the countdown had expired (my screenshot delay) → declined, results shown. Second test clicked right away: 1.9s later the ship was flying again and 281 credits were charged; the revived run went on to ~1,750 m before crashing again.

## 2026-11-24: Run 10, bigger UI (user request: bigger letters, windows take more space)
- UI now scales with the screen (was capped at 1.0: ~1.3x on a 1713x866 window); every TextSize +6/+8; windows enlarged (Hangar 1000x600 with 250x500 cards and big 3D previews, Upgrades 760x700, results 600x440, revive 540x290, daily 700x340); menu buttons 320x84/66, mode buttons 200x58; missions panel moved to the left beside the play buttons (it overlapped the mode buttons). Screenshots of the menu and the Hangar.

## 2026-11-24: Run 11, Robux store + background music
- **Store** (🛒 STORE button top-right of the menu): game passes x2 Credits (doubles run earnings), VIP (+1 shield every run), Galaxy Trail (exclusive trail, shows "🛒 PASS" in the trails row until owned); developer products 5k / 25k / 100k credits. `MonetizationService`: pass ownership on join + on purchase (attribute `Pass_<key>`), `ProcessReceipt` grants credits once per receipt. Everything shows "Coming soon" while the ids in `Config.Monetization` are 0.
- **Music:** "Beyond the Atmosphere" loops in the menu, "Starlight Run" during runs (switches on play / results).
- **Tested:** menu music playing (both 240s tracks loaded); Store window screenshot with the 6 items.
- **For the user:** create the 3 passes and 3 products in Creator Hub (needs the place published) and send the ids.

## 2026-11-24: Run 12, black holes + laser gates (late-run hazards)
- **Black holes** (after 1,500 m): black core (deadly, counts as a rock) with a spinning neon accretion disc and purple glow; within 45 studs (sideways and in depth) they pull the ship toward the core (up to 70 studs/s near it).
- **Laser gates** (after 1,000 m): a red beam across a cell between two posts, blinking with a 1.6s cycle (on half the time, random phase per gate). Crossing a lit beam = crash (shield / bubble protect); slipping through while it's off near the beam pays "TIMED IT!" +10 credits. Beam thickened to 1.4 studs after the first screenshot (too thin to read).
- **Tested** (Head Start 3 → start at 1,200 m): 8 gates in range with 3 lit at that instant (blinking works), 2 black holes. Not yet seen up close: the black hole pull, a "TIMED IT!" pass.

## 2026-11-24: Run 13, gentler start + achievements
- **Self-review:** my test runs (mouse centred, no dodging) crashed at 150-300 m: the field was at full density from the start. Popular runners ease players in → density now ramps from 40% to 100% over the first 600 m (`rampLength`). Next idle test run reached 636 m.
- **Achievements** (🏆 TROPHIES button on the menu): 12 goals with credit rewards (First Flight, Kilometer, Deep Space 5 km, Marathon 25 km total, Crystal Hunter, Combo King x15, Combo God x40, Power Player, Hardcore Hero, Collector, Fleet Admiral, Veteran). Lifetime stats in `profile.life`; paid once (`profile.ach`), listed on the results screen ("🏆 First Flight (+◆100)"), window with ✅ and progress bars.
- **Tested:** run 636 m → results showed "🏆 First Flight (+◆100)"; trophies window screenshot (First Flight done, Kilometer bar at ~64%).
- Daily popup: guard so the same claim is shown only once (the double popup in the test was my script closing it before the claim existed).

## 2026-11-24: Run 14, best-distance marker + lobby leaderboard
- **Best marker:** a see-through gold finish-line disc (ForceField, follows the ship sideways) sits at your best distance for the mode, with a "🏁 YOUR BEST" tag; HUD shows "N m · 🏁 X to best"; passing it pops "🏆 NEW RECORD!". Tested: HUD "65 m · 🏁 113 to best" and the disc in view (made see-through after the first screenshot hid the rocks). Not yet seen: the NEW RECORD popup.
- **Leaderboard:** "🏆 TOP PILOTS" board in the lobby, top 10 best distances, global OrderedDataStore when DataStores work, this server otherwise (footer says which). Tested: board text "#1 Wackzz 179 m · this server"; not yet seen visually.

## 2026-11-25: Playtest feedback, section 1 (bugs & balance)
- **Misaligned PLAY:** PLAY was positioned for its old 260px width (-130) after growing to 320px, and the hover bounce (UIScale) grew buttons from their top-left corner. Fixed both: PLAY at -160, and `Ui.button` re-anchors buttons at their centre so the bounce is symmetric (screenshot while hovering PLAY).
- **Ship sank at launch:** steering followed the cursor's offset from screen centre immediately, and the cursor rests where PLAY was (below centre) → constant downward drift. Mouse steering now starts only once the mouse moves. Tested: 2.5s after launch with the cursor on PLAY the ship is at exactly (0, 0).
- **Difficulty curve:** new `Config.Biomes` (5 rows: speed, rocks, comets, gates, holes, giants) + `Config.difficulty(z)` lerping inside each biome toward the next; biomes are 1,500 m; biome 3 = the old starting difficulty (6 rocks/row); after biome 5 values keep climbing (+12% per loop). Replaced the old per-feature thresholds (cometFrom etc., removed from config). Server distance cap includes the max biome speed. Tested: biome 1 loads ~1,300 rocks vs ~2,000 before; hands-off run 544 m.
- **Zen:** speed x0.5, accel x0.35, rocks x0.45, credits x0.4, `calm` = difficulty frozen at biome 1 and no comets / lasers / black holes / giants; keeps the soft menu track instead of the run music.
- Leaderboard board moved off to the side (it sat behind the menu title).

## 2026-11-25: Playtest feedback, section 3 (feedback)
- **Shield hit:** both options are in so they can be compared in play: (a) the ship already blinks during the post-hit invulnerability; (b) new: a blue ForceField bubble pops around the ship, grows and fades in 0.6s. Tested: flash seen on a real shield hit (Extra Shield bought with DEV credits).
- **Crystal pickup:** a 💎 flies from the pickup point to a new ◆ wallet counter (top-right of the run HUD), which bounces with a coin-collect sound ("Coin Collect", 135483737426662, loads 0.87s). Tested with a Studio-only `DevMagnet` attribute (magnet always on): gem seen in flight, wallet reached ◆ 25.

## 2026-11-25: Playtest feedback, section 2 (gameplay)
- **Roll:** Q / E roll the ship (2.6 rad/s); the camera rolls with it (up vector follows the roll) and mouse / WASD steering is rotated into the rolled view so "up on screen" stays up. Banking is computed in view space. Tested: after holding Q 0.5s the camera was rolled -75° with the ship level on screen.
- **Giant meteorites:** cracked-lava rocks (radius 18-28) entering from the side at 30-50 studs/s, from biome 3 (`giants` column of `Config.Biomes`); they destroy every rock they touch (dust burst) and are deadly like any rock. Tested at 4,500 m: 5 giants in range, 0 rocks overlapping any of them.
- Studio-only test switches (player attributes): `DevMagnet` (magnet always on), `DevStartDistance` (start the run further).

## 2026-11-25: Section 5, galaxies + dev invincibility
- **GOD toggle** (Studio only, menu button under the DEV buttons): attribute `DevGod`, rocks and lit lasers are smashed instead of crashing. Tested: hands-off run still flying after 20s at ~3,000 m.
- **Galaxies** (`Config.Galaxies`, 🌌 button on the menu showing the current galaxy, picker window with a sky preview per card): Milky Way (free), Deep Space 5k, Nebula 15k, Purple Galaxy 30k, Planets 100k or the `PlanetsGalaxy` game pass. Unlock design: `price` (credits) and/or `pass` (Robux) per galaxy, so either can be plugged in. Server `Galaxy` action buys/selects (pass owners get it free); saved (`profile.galaxies`, `galaxy`). The run swaps in the galaxy's skybox and restores the lobby sky after.
- Sky images taken from free Creator Store skyboxes (inserted with approval into ServerStorage, IDs copied, copies deleted; each contained 2 free-model scripts, never run). The first "Deep Space" pick was a sci-fi city skyline → replaced.
- **Found:** skyboxes were almost black because the scene ran at midnight (Roblox dims skyboxes at night) → `ClockTime` 14 in the project file; the lobby now shows the Milky Way too. Screenshots: lobby with the Milky Way, a run in the Purple Galaxy.

## 2026-11-25: Section 4a, mothership hangar lobby
- Lobby rebuilt as a mothership hangar interior (`Config.Hangar` layout shared with the client for cutscenes): metal walls with neon strips, ceiling light panels, back catwalk, crates, crew door, display platform for your ship, launch rail, 4 launch pads, and an open bay door onto the Milky Way behind a see-through energy shield. Leaderboard moved above the catwalk.
- The template Baseplate/SpawnLocation are removed at start (the Baseplate showed through the bay door).

## 2026-11-25: Section 4b, hangar cutscenes
- New client `HangarController`: your current ship sits on the display platform (scaled ×4, slowly turning, rebuilt when you change ship).
- **Launch cutscene** (on PLAY, 2.6 s, Space skips): the ship rolls down the rail, kicks to full thrust with camera shake and FOV punch, and leaves through the bay door; then the run's own camera takes over. Tested: run starts, HUD shows.
- **Arrival cutscene** (after buying a ship): it flies in through the bay door, turns, lands on the platform, and 3 blocky crew members (jumpsuit, helmet, visor) run out of the crew door to it. Tested by buying the Viper.
- Hangar and galaxy cards are named `Card<id>` so tests can click them by path; the hangar list now sorts by LayoutOrder (naming them broke the order).

## 2026-11-25: Section 4c, launch-pad squads
- New server `PadService` + client `SquadController`, remote event `Remotes.Squad`.
- **Joining and leading:** step on one of the 4 hangar pads to join; the first player leads. Step off to leave, and the next member takes over as leader.
- **Leader settings:** galaxy (only galaxies the leader owns, so squadmates get to fly them too), mode, max players (1-4) and friends-only (`IsFriendsWith`, cached). The billboard above each pad shows `PAD n · x/max · 🔒 · galaxy · mode`.
- **Launch:**
  - LAUNCH starts a 3 s countdown.
  - The server starts the run for every member (`GameService:BeginRun`) and moves them off the pad to the spawn.
  - It sends the same seed, galaxy and mode to everyone. `FlightController:Run(ship, mode, {seed, galaxy})` builds the identical asteroid field.
  - Squadmates get a toast when someone crashes ("💥 X crashed at N m").
- The solo menu hides while you stand on a pad and comes back when you step off (not after a launch).
- **Found while testing:**
  - The server kept re-adding the player to the pad: client-side anchoring doesn't replicate. Fixed with `GameService:IsRunning` plus the teleport off the pad.
  - The menu reappeared behind the results after a squad run. Fixed with a launched flag.
- **Tested** (1 player): join, every setting, countdown, launch → Classic run to 884 m → results, pad empty. A 2-player test needs Studio's Test → Clients and Servers (or two real accounts).
- Studio DataStore access is OFF again for this place ("StudioAccessToApisNotAllowed"), so progress doesn't save in Studio right now.

## 2026-11-25: Playtest round 2: rover crew, menu square, Phase, no speed-up
- **Repair crew = robots on a rover:** after a ship purchase, a yellow 4-wheel rover (spinning wheels, tool crate, beacon) drives out of the crew door with 3 robots (tracks, screen face, antenna, welding arm). They hop off around the ship and weld it (spark particles). Tested by buying the Dart.
- **Menu only on the square:** the menu sits in a `MenuGate` frame, shown only while you stand on the spawn square (with a "▶ MENU" billboard over it). Off the square you see the whole mothership, with a hint at the bottom. Squads return onto the square after a run.
- **Phase power-up (👻, purple):** 10 s (+ the Duration upgrade) of flying straight through rocks and lit lasers. The ship turns see-through and flickers in the last 2 s. No near-miss combos while phasing: the first test hit x45 by passing through rocks. Studio switch `DevPowerup` starts a run with any power-up.
- **The game no longer speeds up:** each ship has a constant cruise speed (Scout 140 → Nova 200), reached ~2 s after launch; the biome speed multiplier and its server cap are gone. Hangar cards show Speed / Handling / Shields.
- **Difficulty from patterns:** each biome adds **rock walls** (a 60×60 lattice too tight to fly through, with one hole to thread) and **pillars** (a column of rocks across the cell height). Rock density was lowered a bit to make room (biome 5: 11 → 8 per row). Tested at 4.7 km and 6.2 km: speed stays at cruise.

## 2026-11-25: Battle-royale racing + top-right popups
- **Popups in the top-right corner:** CLOSE!, NEW RECORD!, power-ups and racers out/finished stack under the wallet (max 5, newest on top, fade after 1.4 s) instead of the middle of the screen.
- **The game is now a battle-royale race:**
  - **4 circuits** (`Config.Circuits`): Rookie Belt 2.5 km (free), Comet Alley 3.5 km (40 🏆), Nebula Gauntlet 4.5 km (120 🏆), Inferno Rush 5.5 km (250 🏆). Each maps its length onto a stretch of the biome difficulty curve (`Config.circuitFieldZ`), so harder circuits mean denser patterns, never more speed.
  - **Race flow:** RACE → matchmaking queue (6 s, 3 in Studio, cancelable). Server `RaceService` starts the race: same seed for everyone, bots (marked 🤖) fill to 6 racers.
  - **In the race:** a crash eliminates you (no revive, no head start). Other racers fly as translucent ghost ships with name tags (positions relayed at 5 Hz via `Remotes.Race`, smoothed client-side). HUD shows "3rd / 6 · 🏁 225 m"; a checkered finish line spans the view.
  - **Results:** standings (finishers by time, the eliminated by distance) once every player is done. Trophies by place (12/8/6/4/3/2), credits for the podium (circuit prize, half for 2nd/3rd).
  - Finish time is the client's crossing time, clamped by the server between the fastest possible time and its own clock.
- **Modes removed from the menu** (races use the Classic tuning). The Hardcore mission and achievement were replaced: "Cross the finish line twice" and "Champion: win 10 races". Launch-pad squads now pick a circuit (the leader's unlocks) and race together with bots.
- **Tested:** Rookie race to the finish: 3rd/6, +6 🏆, standings correct, finish distance 2,500 m, time 18.3 s (before the fix it included the 1.8 s fly-through). Bots slowed to 105-150 (they won in 14 s before).
- **Fixed while testing:** locked circuit buttons overflowed (now 2 lines); hangar signs showed through the menu (hidden while on the square, tracked as they replicate).

## 2026-11-25: Playtest round 3: easier circuits, training, customization, crowd stations, pre-race show
- **Easier circuits:** each circuit covers a lower stretch of the biome curve: Rookie 0→0.8, Comet 0.5→1.7, Nebula 1.2→2.6, Inferno 2→3.6 (was 0→1.5 / 1→2.8 / 2→4 / 3→5.5).
- **Bots only fill empty seats:** the public queue waits 12 s for real players (3 s in Studio) and starts at once when 6 have joined. **🤖 TRAIN** starts a private race against bots right away: no trophies, no prize, results say "training".
- **You no longer spawn on the menu:** the spawn is at the back of the hangar; the menu square (with the "▶ MENU" sign) is a separate pad in front of it.
- **Customization** (🎨 CUSTOMIZE, turning 3D preview):
  - 8 paint jobs: Factory, Crimson, Arctic, Toxic, Midnight, Sunset, Chrome (foil), Gold (foil).
  - 6 decorations laid out from each ship's own parts: racing stripes, antennas, spoiler, red/green wing lights, engine flames, halo.
  - 3 new ships on existing models: Blaze (Dart), Specter (Phantom), Titan (Nova, 3 shields).
  - Racers' paint and decoration show on the ghost ships and on the pre-race grid; bots get random ones.
- **Spectator space stations** along every circuit: hull, glass dome, antenna, a big screen with the circuit name, spotlights, flags and a 4-tier grandstand of fans who jump, harder as you fly by. One near the start, then every ~900 m alternating sides, and one each side of the finish ("🏁 FINISH 🏁"). Built ahead of the ship, removed once passed.
- **Pre-race show** aboard the mothership (9 s, 5 s for training; the server's start time includes it so everyone launches together):
  1. A holographic presenter on a floating stage welcomes the pilots (speech bubble, typewriter text); the screen above the bay shows "🟢 ROOKIE BELT · 6 PILOTS".
  2. The camera dollies along the grid of all racers' ships (name tags, yours ⭐ gold).
  3. Countdown: 3 lights over the bay go red one by one, big 3-2-1, all green, "GO!", then the launch.
  - Space skips to the countdown, which still waits for the real start.
- **Found:** a race once rendered empty with the camera reset to Custom (couldn't reproduce). The run now re-asserts the scripted camera every frame. The speech bubble didn't render with AlwaysOnTop, so it is sized in studs without it.

## 2026-11-25: Playtest round 4: cradles, RACE gate, shocked crowd, group launch, skip vote
- **Ships stand on metal cradles** instead of hovering: base plate, hydraulic column with a glowing collar, saddle and two braces, sized from each ship's bounding box. Used for the display ship (raised so the column shows; it turns on top), the arrival (the cradle waits on the platform and the new ship lands on it) and every ship on the race grid.
- **RACE gate over the menu square:**
  - Two pillars with neon trim and checkered flags, a crossbeam with gold trim, and a lit "🏁 RACE / step on the pad" panel readable from both sides.
  - A turning hologram ring above the pad.
  - Glowing floor arrows from the spawn to the pad.
  - Four light posts with red rope barriers.
- **Shocked crowd:** when a ship crashes within 450 m of a grandstand (yours or a racer eliminated near it), the fans freeze, lean back from the track trembling with heads tilted, and 😱 / 😮 / 🙀 / 😨 bubbles pop over their heads for 3 s. The crowd keeps animating during the slow-motion crash.
- **New race launch (replaces the solo rail launch in races):** at GO, every racer lifts off its cradle and the pack blasts out of the bay together (slightly staggered, squeezing through the door), the camera chasing your ship among them.
- **Skip vote:** SPACE during the pre-race show votes to skip and shows "Skip votes: x/y". When more than half of the real players in the race voted, the server moves the start forward for everyone (3 s countdown + launch) and every client's show cuts to the countdown, so racers still launch together. Solo = 1/1 skips.
- **Tested:** cradles on the display and the grid, gate, a 1/1 vote skipping to the countdown, group launch, and a crash in front of the start grandstand (shock bubbles seen 1.6 s after the start).

## 2026-11-26: Logical lobby
- A floor-to-ceiling glass wall (with mullions, rail and a neon sill) right behind the RACE gate seals off the launch deck: you watch the bay, the parked ship and the race grid through it but can't walk past the gate (tested: stopped at z = 27.7).
- Squad pads moved onto the concourse (two on each side of the gate). Crates and the crew door moved to the deck side.
- Two doorways in the back wall, with signs over them:
  - **Ship Shop:** a showroom with every ship parked on a cradle (name and price or OWNED; prompt "Buy"/"Select" opens the shop), a counter with two terminals and a robot clerk.
  - **Pilot Lounge:** terminals (E) for CUSTOMIZE in a glass paint booth, UPGRADES at a workbench, GALAXIES under a big galaxy-map screen, STORE at a vending machine and TROPHIES at a trophy case, plus couches, a table and plants.
- The terminals open the same windows as the menu buttons (`UiController.Openers`, ProximityPrompts with an `Opens` attribute).

## 2026-11-26: Playtest round 5 (sections 1, 3, 4)
- **1. Quick fixes:** the Store list scrolls (the 100,000 Credits row was cut off); explosions 0.9 → 0.3 volume (under the music at 0.35). Menu music untouched.
- **3. Race flow:**
  - Mario Kart countdown: 3 / 2 / 1 slam in (red, orange, yellow) with a beep each, the lights flash on; GO! is green, higher-pitched, with a shockwave ring and sparks.
  - Respawns instead of elimination, in every mode: a crash costs a 4 s cooldown ("RESPAWN IN 3"), then you relaunch where you crashed with 2 s of invulnerability. Circuits are 60% longer (4 / 5.5 / 7 / 8.5 km). Bots crash and respawn too.
  - The race ends 30 s after the first finish (the rest are DNF, by distance).
  - Ring boost: 1 s of invulnerability with a pulsing golden aura.
  - Squads race team vs team: launch-pad squads queue for rival squads on the same circuit; bot teammates fill teams (2 teams of 4, or 3-4 teams of 2) and bot teams fill the rest. Points by finishing place (15, 12, 10...) are summed per team. A crashed racer only respawns if a teammate is still flying when the cooldown ends, otherwise they're out. Team-coloured name tags.
- **4. End of race:**
  - Spectating after you finish or drop out: chase cam on any racer (< >) or CROWD cam from the nearest grandstand; the field streams around the racer you watch.
  - Podium for the top 3 at the finish line, between the two finish grandstands: gold/silver/bronze steps, their ships, checkered flags, confetti and fireworks, orbiting camera (Space skips).
  - Fans in every grandstand hold flags with racers' names.
  - Galaxia News: a holographic front page (scanlines, flicker): headline ("X WINS THE ROOKIE BELT!", or the winning team), sub-headline (2nd place, or "Photo finish!" under 0.6 s), a crash story ("X crashed 3 times!") with a crash photo, "Pilot of the day" with your ship and a quote, and a standings ticker. Photos are ViewportFrame scenes (the podium clone, a rebuilt crash).
  - Soft transition: fade to black, back to the lobby, fade in to the results.

## 2026-11-26: Playtest round 5 (section 2: hangar and customization)
- **3D hangar instead of the flat Customize panel:** HANGAR (menu button or the lounge terminal) fades into the mothership hangar. The camera orbits your ship on its display cradle (< > / A D turn, - + / wheel zoom, kept in front of the glass wall). A side panel has tabs: SHIPS (switch between owned ships, buy others), PAINT, DECOR, BUILD.
- **Clean paints:** finishes are smooth with reflectance (gloss, chrome, gold, matte) instead of the crumpled Foil texture. New: Pearl (chrome) and Carbon (matte).
- **Combinable decorations:** each decoration toggles on/off (stripes + lights + flames + spoiler...); None removes them all. Saved as a list.
- **Modular building (v1):**
  - 7 parts: hull block, wing plate, fin, cockpit, thruster (with its own engine jet), seat, light. 8 colours.
  - Click on the ship to place a part: it snaps to a 0.25-stud grid against the face you clicked, with a see-through preview following the mouse. R rotates, DELETE tool, UNDO, CLEAR, SAVE.
  - Up to 30 parts per ship. Saved per ship on the server (validated: known parts, on the grid, within 6 studs).
  - Built parts show everywhere the ship appears: hangar display, races, ghost ships, pre-race grid, podium.

## 2026-11-26: Playtest round 5 (sections 5 and 6)
- **5. Crowd reactions:** each grandstand has a jumbotron over the track (readable from the stands and the track). On a crash nearby it flashes "<NAME> CRASHED!" in red. Half the fans look up at the jumbotron, the others turn their heads toward where the crash happened (with the shocked faces and the lean-back).
- **5. Holographic ads** (invented brands in `Shared/Ads`: Nova Cola, Zero-G Noodles, Hyperion Drives, Quasar Energy, Orbitz Bank, Pulse Visors): see-through glowing panels with scanlines above every grandstand and on the mothership's walls. Four of them are sponsor decals for ships (DECOR tab, 1,200 each, combinable).
- **6. Audio:**
  - The menu music is unchanged.
  - An electric-guitar layer (APM rock track) runs under the race music and swells in the final 1.2 km and while boosting; the base track ducks a little.
  - Crowd cheering loops in races and swells as you pass a grandstand (silent while it's shocked), a gasp on crashes near the stands, and a roar at the finish line and the podium.
  - Gibberish voice for the presenter: one blip every two letters at a random pitch while the speech bubble types (no real speech).
- **6. Thruster VFX:** every engine (main, Nova's side pods, built thrusters) has a white-hot core, a coloured plume and heat sparks; under boost the core lengthens, the plume grows, sparks fly and the engine light brightens.
- **Found:** the "empty race camera" seen in earlier tests is Studio's MCP execute tool resetting the camera to Custom after test scripts, not a game bug (the run's per-frame camera guard stays as a safeguard).

## 2026-11-26: Cheers, a livelier hangar, right-drag in the garage
- **Cheering:**
  - Close dodges ("CLOSE!") trigger a short crowd cheer, louder with the combo; the nearby grandstands jump harder for a moment.
  - Spectators on the hangar catwalk cheer through the whole pre-race show, with a burst as each racer's name lights up on the grid and a roar at GO.
- **More life in the hangar** (`HangarLifeController`, client-side decoration):
  - A giant screen over the deck streams a live simulated race as a 2D broadcast: stars and asteroids scrolling, six ship icons in their paint colours with names and positions, crashes, "X LEADS" / "X CRASHED!" banner, blinking LIVE.
  - A live standings board for that race on the right wall.
  - A Galaxia News screen on the left wall cycles headlines with a scrolling red ticker; your last race's headlines become the top stories.
  - Catwalk crowd (idle sway, cheering on cue) and four hover drones with blinking lights under the ceiling.
  - Two wall ads were raised so they don't overlap the screens.
- **Garage:** right-click + drag turns the view around the ship (wheel zooms). The < > - + buttons are replaced by a hint.
- **Found:**
  - SurfaceGuis behind the Glass material don't render, so the big screen hangs on the concourse side of the glass.
  - 3D ViewportFrames don't render on world screens here (a test cube in front of the viewport camera stayed invisible), hence the 2D broadcast. The on-screen Galaxia News page photos are unaffected.

## 2026-11-26: Start flash, floating flags
- **White flash at the race start** hides the cut from the launch cutscene to the race: fade to white in 0.12 s, the race starts underneath, then the white fades away over 0.8 s (measured: opaque at 0.2 s, clear at 1.0 s).
- **Floating flags:**
  - The fans' name flags now ripple like cloth (the name panel and two tail strips swinging in a chain) instead of moving as stiff plates.
  - Four big flags with racers' names float above every grandstand in zero gravity: bobbing, drifting, rippling, with a glowing beacon on top.

## 2026-11-26: Bigger garage view, bigger podium
- **Garage:**
  - The camera orbits a full 360° around the ship. The glass wall and its frame bars, the crates near the platform and your own character are hidden (on your screen only) while in the garage.
  - The camera stays inside the hangar walls. Zoom goes out to 80 and you can tilt up to a near top-down view (80°) for building.
  - The X has a name (`Close`) for tests.
- **Podium:**
  - Steps 26 studs wide (were 14), heights 12/8/5, ships scaled ×5.5 (were ×2.2), name tags, flags, confetti and fireworks scaled up.
  - The real reason ships looked like board-game pieces: the podium camera kept the race's wide boost FOV (~107°). It is now 50°, orbiting at 72 studs.

## 2026-11-26: Podium and news photos show real ships
- **Bug:** ships built for the podium and the Galaxia News photos were never assembled. `buildShip` only creates parts with an `Offset` attribute (the race places them every frame), so they stayed piled on one point: the "monopoly figure" blocks.
  - `RaceShow.assemble` now lays the parts out before scaling or moving. The pre-race grid and the showroom were already fine.
- **Podium:** each ship is scaled to fit its 26-stud step (up to ×5.5) and turned three-quarter toward the camera, swaying gently.
- **News photos:**
  - The podium photo is framed tighter.
  - The crash photo shows the ship tumbling off the asteroid it clipped, a three-layer fireball and debris.
  - The "Pilot of the day" photo is auto-framed on the ship.

## Overhaul phase 0-1: art direction, atmosphere and lighting
- `ART_DIRECTION.md`: mood, 6-colour palette, lighting/post values, materials, effects, camera, UI, audio, gameplay gaps.
- `src/client/Atmosphere.luau` owns the look (lobby/race/menu/boost). Future lighting, indigo ambient, tuned bloom, colour grade, no sun rays.
- Generated "Indigo Void" skybox (default galaxy), fog fades rocks into the horizon indigo; run origin moved to y=120.
- Still off: grey textured rocks, yellow lobby pads, cartoon UI (phases 2 and 6).

## Overhaul phase 2: materials and colour
- `src/shared/Style.luau`: snaps every part in Lobby / Pad* / HangarLife / HangarClient / Showroom / Run to the nearest palette tint, swaps Rock/DiamondPlate/Wood/Fabric/Grass/Foil... for SmoothPlastic/Metal. Neon only cyan/red/white, with calibrated "render" values so bloom shows the real hue. Orange neon only with `StyleReward` (crystals, shop counter). Skips Model "Ship", characters, `StyleKeep` (fan skin, rocks).
- Asteroids: SmoothPlastic, biome tints of indigo (Ice cyan-ish, Inferno red-ish), lit/shadowed per rock. Crystals orange. Powerups on palette. Boost aura orange.
- Race grade: less saturation and a white rim light so the rocks stay grey-indigo.
- Still off: rock silhouettes are spheres/blocks (phase 4), the white factory ship (phase 4), the cartoon UI (phase 6).

## Overhaul phase 3 + circuits: effects, game feel, shaped tracks with laps
- `src/client/Juice.luau`: edge vignette pulses (red on crash / shield hit), flashes, radial speed streaks while boosting, FOV kicks and decaying shake read by the flight camera.
- Flight: eased FOV (70 to 95, +12 boost), boost colour punch (Atmosphere.boost) + streaks, short white wingtip trails (cyan on boost), cyan ring shockwave + FOV kick.
- `src/shared/Track.luau`: circuits are closed loops (Rookie oval, Comet figure-8 with a 177-stud crossing gap, Nebula hills + corkscrew, Inferno hairpins with climb/dive), resampled by arc length, banked up to 35° in turns, start on the flattest straight heading -Z. Tightest turns 175-230 studs.
- Flight works in track space; `F(x, y, z)` / `W(x, y, z)` map to world. Races are a tube (80 x 50) with soft walls, cyan corner markers every 160 studs, 4 checkpoint arches per lap (split time, flash, chime, FOV kick), the start/finish line counts laps. HUD: place, LAP n/N, lap time, best lap, metres to go.
- Laps: Rookie 2, Comet 2 (long), Nebula 3, Inferno 2; total distances unchanged so the server is untouched.
- Studio switch `DevUnlock` (set on the server) lifts the trophy lock for tests.

## Bigger mothership lobby + staff bots
- Hall 160x50x150 -> 320x60x270 (bay door 120 wide). The plaza players walk in (deck glass to back wall) is now ~320x105 instead of 160x49; the launch deck behind the glass is deeper too.
- Plaza: indigo floor with cyan lanes, RACE gate on the main lane (spawn at the back), squad pads spread to x = +-80 / +-120, cyan lamp posts, two hologram centrepieces on pedestals (planet with orbit rings and moons + GALAXIES terminal, floating orange crystal + STORE terminal), planters and benches, four wall kiosks with lit signs (TROPHIES, UPGRADES, HANGAR, CUSTOMIZE). Ceiling lights cover the whole hall.
- 12 staff bots (HangarLifeController) walk between random plaza spots avoiding the gate and centrepieces, pause, some carry tablets.
- Fixes for the new size: race intro grid placed relative to the bay door, leaderboard and side screens moved, showroom/shop counter +60 z (rooms follow the back wall).

## Feedback round: finish gate, crew with arms and speech, ship shop rework, soft walls
- Movement test (Studio): straight flight constant 140 st/s, camera locked, track frames smooth (0.24-0.26 deg per stud), steering reaches both tube walls, race -> podium -> news -> lobby works and the character walks after. Found and fixed: the hard tube walls stuck the ship to the edge (lost all sideways speed). Now a soft bounce plus a faint cyan edge pulse.
- Finish line: the big checker wall is replaced by a start/finish gate. Two charcoal pylons with red strips, a crossbeam banner (LAP n/N, FINISH), a thin matte checker band, floodlights and a faint cyan energy curtain.
- `src/client/Crew.luau`: crew with arms, hands, faces and talking mouths; poses (walk, stand, weld with sparks, sit, inspect with tablet); speech bubbles (typewriter + gibberish blips); idle crew chat in pairs; crew near the player turn and greet them (last race result, ship, trophies). Plaza staff use it.
- Ship Shop reworked from the hangar references: dark metal deck, orange bay outlines and codes, landing pads with cyan rims under hanging work lamps (spotlights), fuel domes with steam vents behind a catwalk, gantry crane, cables, ambient panels. Ships parked bigger (x2.4) with info stands (name, stats, price/OWNED). Crew: clerk (own lines), welder, inspector, aisle mechanic, service droid. Lounge: two pilots chatting on the couches. Rooms now 100 deep, 34 high.

## Light hub
- The lobby is now a white hub: walls, floor, ceiling, room floors white / light grey (LobbyService METAL/DARK, deck, plaza floor, shop deck); charcoal stays for accents. Style has three light-grey tints.
- Atmosphere.lobby: neutral bright ambient, exposure -0.15, bloom threshold 2.4 so white walls don't bloom. Races keep the indigo look (Atmosphere.race resets everything).

## Open hub layout, lounge life, guide arrows, onboard broadcast, movement fixes
- Movement (tested frame by frame in Studio): the tube-wall bounce flipped the ship's bank from -24 to +6 degrees in one frame and kept shaking while steering into the wall. Replaced by a cushion: outward speed fades to zero over the last 12 studs (Config.Run.tubeCushion), no flip; a light cyan pulse only on arrival. Retested: roll changes stay smooth into/along/away from walls, with Q/E roll, and on quick reversals.
- Lobby walking: all thin floor overlays (plaza floor, lane lines, bay lines, aisle marks, codes, rugs) are non-colliding decals; walking across them now stays in Running with a steady height. The shop counter moved off the aisle entrance (it blocked walking in).
- Layout: no rooms behind the back wall any more. Hall 360x410. Race zone in front (gate, pads, centrepieces, kiosks); behind it, on both sides of the main lane, the Pilot Lounge (left) and the Ship Shop (right) as open zones with hanging signs and light planter borders: you see both from the spawn.
- Pilot Lounge filled: Orbit Bar (bartender who watches you, stools, bottle shelves), two seating areas on rugs, TV wall with live race standings, arcade cabinets, pool table, snack table, bean bags, trophy case, vending and coffee machines, plants, pendant lamps; 12 pilots sitting, playing, chatting.
- Crew: legs with knees (thigh + shin + boots) so sitting is correct; kneel pose fixed; `watch` option: the clerk and the bartender turn to look at the nearest player (else a crew member nearby).
- Guide: chevrons along the main lane light up in a wave toward the glowing square; a cyan ground arrow in front of you points at the square while you're in the hub and far from it.
- Catwalk crowd moved behind the railing (it clipped through it).
- Big screen: onboard chase-cam broadcast like real gameplay (indigo tube, cyan brackets bending through turns, checkpoint arches, rocks, rivals ahead with names, streaks, LIVE/lap/top-3/onboard HUD, crash alerts, camera cuts between pilots).

## Standalone rooms in view, player-sized crew, ad drones, screen crowd, edge barrier, no tiny rocks
- Lounge and Shop are enclosed rooms (walls, ceiling, interior lights, lane windows, neon trim) right in front of the spawn (fronts 41 studs ahead), front doors next to the lane with big lit signs readable on spawn, plus lane-side doors. Layouts shared via Config.Hangar.lounge / showroom so server build and client crew match. Shop: aisle straight in from the door, bays in four columns, counter (lowered) at the end of the aisle facing the door, fuel domes with steam on the roof.
- Crew scaled to a player's height (S = 0.74, checked: clerk 5.1 vs player 5.0 studs); tablet holders walk normally with the tablet tucked under the arm (the raised arm while walking looked like holding something behind).
- Holo ads now fly on drones (rotors, cables) over the hub; wall ads removed. Camera drones keep blinking.
- Balcony of fans in front of the big screen, watching it.
- Rocks min size 8 (was 4): no tiny dots.
- Race edge: a translucent yellow barrier with glowing edges fades in within 22 studs of a tube wall, angled toward the ship so the chase camera sees it.
- Guide arrow hidden inside rooms.

## Route splits: alternative paths
- Twice per lap (Config.Run.splits at 30% and 68% of a lap, 340/320 studs) a solid divider splits the tube: SAFE lane on the left (70% of the rocks removed), BOOST lane on the right (50% more rocks and a weaving chain of orange boost rings every 48 studs, each giving the ring speed burst). Same spots every lap.
- Signs over both lanes 90 studs before the fork, "ROUTE SPLIT AHEAD" popup, a lane popup once you're in. The divider (charcoal pylons, cyan face on the SAFE side, orange on BOOST, red tip) widens over 50 studs, gently easing you to the side you were on; it's solid (cushion like the tube walls). Rocks never spawn in its band.
- Tested in Studio: flying straight with no input, the ship eased from x = 0 to 11.2 between 600 and 666 m and stayed in its lane. Server untouched (distance-based).

## Phase 4 (part 1): hero ship colours, faceted asteroids
- Ships on the palette: Scout = racing red hero (reference ship), Dart white, Blaze orange, Viper cyan, Specter pale, Phantom charcoal with red glow, Titan deep red, Nova indigo. Charcoal trim, cyan canopy glass, a racing stripe down every hull (white, or charcoal on pale hulls).
- Asteroids are low-poly: faceted boulders (a cube and a second cube turned through it), bevelled slabs, faceted clusters. No round balls left.

## Route forks (replaces the half-tube split) + light edge grid
- The splits are now real forks: the tube divides into two separate routes that rejoin later (Config.Run.splits at 26% and 64% of a lap, 640/600 studs). BOOST climbs high and a little right (denser rocks + a weaving chain of orange boost rings); SAFE dives low and a little left (sparse rocks). The routes open over the first 30%, stay ~190 studs apart vertically, merge over the last 30%. A layer of giant faceted asteroids fills the gap so you can't see across.
- Your lean when the fork starts picks the route (up/right = BOOST, down/left = SAFE); you then ride that route's tube (walls, cushion and edge grid follow it), and the ship and chase camera pitch / yaw along the route's climb or dive. Tube markers and checkpoints are drawn around both tubes; rival ghosts take one route each (by name). Signs "SAFE (low)" / "BOOST (high)" before the fork.
- Tested: holding W into the first fork took the BOOST route; the ship's offset from the main line went (0, 45) -> (55, 140) between 530 and 710 m.
- Edge barrier: replaced the thick yellow panel by a faint grid of thin lines lying on the wall next to the ship (fades in over the last 18 studs).

## Phase 6 (part 1): UI overhaul, smooth holograms
- `Ui.luau` restyled globally: Gotham fonts (LuckiestGuy/FredokaOne removed everywhere, world signs too), charcoal panels with a thin light border, Arsenal-style buttons (accent bar, uppercase, sheen, red bar on hover). Old rainbow colours map to roles: green "go" / Colors.good -> red call to action, yellow -> orange (rewards), everything else -> charcoal.
- About 100 emoji removed from the UI; power-ups, upgrades and circuits have short text/glyph tags; trophies use a plain star.
- Menu: letter-spaced white logo with a cyan underline, dark gradient backdrop, the RACE gate's panel hidden while the menu is open, selected circuit in red.
- Holograms (ring over the menu square, planet orbits/moons, floating crystal) were animated on the server at 20 Hz and replicated at ~12 fps: now the server only tags them and every client animates them each rendered frame (tested: moves on 119 of 120 frames).

## Phase 5 (part 1): free gifts, hub top bar; easier asteroid field
- `GiftService` (server) + `HubController` (client): 9 timed free gifts (1 to 30 minutes in the server, 100 to 5,000 credits), validated on the server (SessionStart / GiftsClaimed attributes, Studio switch DevGifts). White simulator-style popup with chunky cards (cyan = ready, grey = claimed, countdown), a FREE GIFTS button with a red badge counting ready gifts. Leaving resets the timers.
- Hub top bar: white credit pill (orange icon, "+" opens the store) and trophy pill; hidden during races.
- Asteroid density roughly halved in every biome, walls/pillars halved, per-cell cap 14 -> 8 (playtest feedback: too hard).
- Glyphs Gotham can't draw (X mark, misc icons) replaced by X / dots.

## Round, chunky UI; UI sounds; tested both fork routes
- Rounder popular-game look: buttons have 18px corners, a chunky outline (darker shade of the colour), a glossy top highlight, outlined text on coloured buttons and a bigger bounce; panels get 20px corners and a thicker border; every Ui.corner is rounder.
- UI sounds on every button (soft tick on hover, click on press).
- Hub pills hidden while the menu is open and drawn under the main UI (windows cover them).
- Tested: SAFE route (S at the fork) went to (-55, -139) with the "SAFE ROUTE" popup; the halved asteroid field is clearly more open; full race to the Galaxia News works.

## Reward animation
- Any credits / trophies increase plays a reward animation (HubController.Reward): 5 to 16 coins (or stars) burst out of the source (the claimed gift card, else the middle of the screen), curve into the pill, each arrival bumps the pill and plays a rising coin sound, then the number counts up. The pills show above menus / results while it plays. Purchases (decreases) just update the number.
- Tested with the Studio dev credits: 16 coins in flight, pill counted 200 -> 50,200 after they landed.

## Free Gifts = daily calendar
- Gifts are now one per day (UTC): Day 1..9 (200 to 6,000 credits), then it loops; claimed by hand with CLAIM, saved in the profile (profile.daily); missing a day restarts the streak at Day 1. Replaces the old automatic daily login reward (GameService._daily and Config.DailyRewards removed).
- Cards: DAY n, amount, CLAIMED / CLAIM! / "in 13h 06m" (readable countdown to tomorrow) / LOCKED; only today's card claims; badge 1 when today's gift is ready. Studio switch DevGifts (server attribute) makes today's gift claimable again.
- Tested: Day 1 claimed (credits 0 -> 200 with the coin animation), Day 2 counting down, badge cleared.

## Level card; arrival camera; dev buttons
- Top-left level card: rounded charcoal card, orange round badge with the level number, 10 rounded XP segments and the XP text.
- New-ship arrival cutscene camera moved onto the deck by the glass (it was inside the RACE gate's flags).
- Studio-only DEV / GOD buttons moved to the bottom right (they sat under the Roblox top bar and couldn't be clicked).

## Loading screen; RACE pad ring removed
- ReplicatedFirst loading screen (src/first/Loading.client.luau): indigo gradient, drifting stars, letter-spaced logo, orange progress bar, status line and rotating tips. Removes the default Roblox screen and lifts only once the place is loaded, the Lobby exists, its assets are preloaded (PreloadAsync), the character has spawned and the client controllers have started (ClientReady attribute); 1.6 s minimum, 25 s safety timeout, 0.6 s fade.
- The dashed cyan hologram ring over the RACE pad removed (server parts and client animation).
- FREE GIFTS badge starts hidden (it showed the placeholder "Label" until the first server update).
- Tested: loading screen shows and fades into a fully built lobby; no HoloRing parts left; badge shows 1.

## No coin / XP display during races
- Hub pills (credits, trophies) and FREE GIFTS now hide from the pre-race intro / launch cutscene on (client attribute InRace, set when a race starts, cleared back in the lobby); before, they only hid once the race world existed.
- In-race HUD: the top-right coin wallet and the credits in the stats line removed; pickups still play the coin sound. Earnings show in the results.
- Tested: training race intro and race show no coin counters; after the Galaxia News, InRace clears and the hub returns with the results (+2,315 credits, +467 XP).

## Loading screen waits for everything
- The loading screen lifted while assets were still streaming in. It now waits for: the place, the Lobby, the character (plus RequestStreamAroundAsync if streaming is on), the client controllers (ClientReady, now 1.5 s after start) and the client-built worlds (HangarLife, HangarClient); then preloads every asset in Workspace, Lighting, SoundService and PlayerGui (two passes, progress from the request queue), and lifts only once the download queue has stayed empty for a full second. Minimum 3 s, safety timeout 45 s.
- Not yet tested in Studio (MCP disconnected).

## Money, XP and trophies in the top-right corner
- Hub pills moved from the top centre to a stack in the top-right corner: credits (orange, "+" opens the store), level / XP (red badge with the level, "XP / next XP" and a red progress bar), trophies (cyan). The reward animation flies coins into the pills wherever they are.
- Roblox's player list (top right) turned off so it doesn't cover them.
- Not yet tested in Studio (MCP disconnected).

## Gifts window over the menu; asteroids halved again; tests of the last round
- Gifts window is modal: its gui goes above every window while open (DisplayOrder 30) and it closes when the menu (or a race) opens. Before, stepping on the menu square with it open drew the menu straight over it.
- Menu level card moved below the Roblox top-bar buttons (it sat under them).
- Asteroids halved again on every circuit (rocks, rock walls, pillars, comets, giants in Config.Biomes); the climb from Rookie Belt to Inferno Rush keeps the same ratio. Ring gates and black holes unchanged.
- Tested: loading screen went through every stage and lifted with an empty download queue (~3 s in Studio, assets cached); top-right money / XP / trophy pills; gifts window open -> menu square -> window closed, menu clean; training race runs with the lighter field.

## Asteroids halved once more
- Config.Biomes rocks / walls / pillars / comets / giants halved again on every circuit (a quarter of last week's field); ratio between circuits unchanged. Tested: Rookie Belt race start shows a sparse field.

## A sky per circuit; asteroids tuned with a crash test
- Each circuit has its own sky, fog colour and colour grade (Config.Circuits galaxy / fog / tint): Rookie Belt = Indigo Void (blue), Comet Alley = Milky Way (cool blue), Nebula Gauntlet = Nebula (purple), Inferno Rush = Deep Space with red fog and a warm grade. The pre-race show switches the bay-door sky to the circuit's (and a third of its grade) from its first shot, so the launch already shows where you're going.
- The skybox you own / pick (Galaxy) is now the mothership's sky in the lobby (refreshes when it changes).
- Studio test aids: RaceCrashes (client attribute, crashes in the current race) and DevPilot (client attribute: an autopilot that sees rocks 0.25-0.9 s ahead and dodges like an average player).
- Crash test loop: Rookie Belt 0 crashes; Inferno Rush 4 crashes -> asteroids halved again (Config.Biomes, all circuits) -> Inferno Rush 1 crash, finished 1st.

## SHOP: packs, skyboxes, asteroid styles, trails
- New ShopController: one white rounded window with four tabs of cards, opened by the SHOP button in the top-right stack (and the menu's SHOP / sky buttons, which replace the old Robux store and galaxy windows):
  - PACKS: Robux developer products (Starter Pack = 15,000 credits + Magma asteroids + Nebula sky, "BEST VALUE"; 5k / 25k / 100k / 300k credits) and the game passes. Real prices load from MarketplaceService once the ids are set.
  - SKYBOX: the mothership's sky (previews show the skybox).
  - ASTEROIDS: new cosmetic, Config.AsteroidStyles (Classic, Glacier, Magma, Gold Rush, Crystal, Candy) with turning 3D previews; recolours / re-materials every rock of your races, glowing seams for Magma / Crystal / Candy.
  - TRAILS: the engine trails, preview streak in their colours.
- Server: profile.rockStyles / rockStyle (attributes RockStyle, OwnedRockStyles), Request "RockStyle" (buy / equip), MonetizationService:Grant (credits + bundled style / sky, used by ProcessReceipt), Studio-only "DevBuy" to test a pack's grant without a product id.
- Coins fly from the bought pack's card into the money pill.
- Tested: Starter Pack (Studio grant) -> +15,000, Magma + Nebula owned and equipped, lobby sky switched; Glacier bought for 8,000 (15,000 -> 7,000) and equipped; every tab rendered; a race shows the Glacier rocks.
- Robux purchases themselves need real developer product ids (Config.Monetization, id = 0 for now).

## One clear colour per circuit
- Circuits recoloured so they can't be confused: Rookie Belt blue, Comet Alley green, Nebula Gauntlet purple, Inferno Rush red (fog colour + colour grade in Config.Circuits).
- Dark skyboxes ignored the grade, so races now get a "sky wash": six thin, half see-through panels boxed around the camera just past the fog end (they render in the fog colour) that tint the whole sky in the circuit's colour (Atmosphere.setWash; removed back in the lobby).
- Pre-race show: a translucent neon curtain in the circuit's colour across the bay door, so the countdown and the launch already show the colour.
- Tested in Studio: Comet Alley bay door and race green; Inferno Rush bay door and race red; Nebula Gauntlet race purple; no seams.

## Shop pictures, real route forks, route arrows
- Shop cards show what you buy: coin piles (bigger for bigger packs), the Starter Pack's Magma rock over its Nebula sky, x2 coins / VIP badge / trail / sky for the passes, and on TRAILS the hero ship with its engine bursting in the trail's colours (animated neon blocks: ViewportFrames don't show particles).
- Route forks are paths of their own: about twice as long (1300 / 1200 studs), further apart, and while apart each route wanders its own way (BOOST climbs and dips, SAFE swings). Each route is a tunnel of neon frames in its colour (SAFE cyan, BOOST orange), with a splitter where they part; the giant rock slabs between routes are gone.
- Route arrows: while a route carries the ship, three chevrons in the route's colour pulse one after the other on screen, pointing the way it goes, so players see the track is moving them.
- Tested in Studio: shop PACKS and TRAILS screenshots; Rookie Belt race through a fork with arrows, both tunnels visible, no script errors.

## Loading screen knows when things are really loaded
- Assets: lists every texture, mesh, sound, sky (incl. all circuit skies) and UI image by content id and follows each one with ContentProvider:GetAssetFetchStatus until it is loaded or failed, showing "LOADING TEXTURES n / total"; extra passes catch anything built meanwhile; failures are logged.
- Lighting: the real "half loaded" look was the light grid (floor glow from the neon strips and lamps) filling in for several seconds after the screen lifted. New "LIGHTING UP THE HANGAR" stage keeps the screen up 5 s while the 3D view renders behind it, and until the frame rate has settled.
- Tested in Studio: 65/65 assets tracked; first frame after the fade already has the cyan floor glow, lights and crew (before: flat white floor for ~7 s).

## Real coloured skies per circuit
- The circuits were still using near-black skies (Milky Way, Nebula) under a colour wash. New skyboxes from the Creator Store (free, Spacescape-style): Blue Nebula (Rookie Belt), Green Nebula (Comet Alley), Red Inferno (Inferno Rush); Nebula Gauntlet uses the existing Purple Galaxy.
- The three new skies are also sold in the shop (10k / 20k / 50k) for the mothership; sky cards say which circuit uses them ("The sky of Comet Alley").
- The colour wash over the race sky is fainter (0.75 transparency) so the skies show.
- Tested in Studio: sky previews, Comet Alley race green, Inferno Rush race red, SKYBOX tab lists the new skies.

## Fix: "teleports" in route forks, arrows removed
- Bug: the longer forks (1300 / 1200 studs) were longer than short laps allow (Rookie lap 2000, Nebula 2333, Inferno 2750): the two forks overlapped and the second ran past the lap line, so mid-fork the route was picked again and the ship jumped ~170 studs to the other path. Forks are now capped at 30% of a lap (never overlap, never cross the lap line).
- Route arrows removed (not needed).
- Measured in Studio with the autopilot: no camera jumps during Rookie Belt / Inferno Rush races (only the finish cinematic cut); frame rate the same inside and outside forks (~52 fps in Studio under Wine), the rare slow frames happen everywhere (Wine/DXVK stutter), not when forks are built.

## Branch menu-ui: main menu instead of the walkable lobby (experiment)
- Config.MenuMode = true: no plaza, rooms, crew, showroom, launch pads or deck glass; characters are parked out of sight. Only the hangar shell stays (the garage and the race show use it).
- New MenuController: full-screen main menu over your ship on its platform, with the open bay door and space behind it, camera drifting slowly. Left: ASTEROID RUSH logo, PLAY / GARAGE / UPGRADES / SHOP, daily missions; right: the hub pills, SHOP and FREE GIFTS (moved under the pills).
- PLAY screen: the 4 circuits as cards in their own sky and colour (difficulty bars, laps, length, best time, locked veil with the trophies needed), RACE (online queue) and TRAIN (bots).
- Focus on the racing: no podium and no Galaxia News after a race, straight to the results (AGAIN races once more).
- Circuit colours now match their skies (Rookie blue, Comet green, Nebula purple, Inferno red).
- Tested in Studio: menu, PLAY screen, TRAIN race start to finish, results, back to the menu (credits, XP, missions updated), GARAGE.

## Branch menu-ui: try before you buy in the garage, no BUILD tab
- Clicking a ship, paint or decoration you don't own now shows it on your ship in the garage (decorations on top of the ones you wear), with a "TRYING ON" line, the card outlined, and a BUY bar (name, price, BUY / NOT ENOUGH, CANCEL).
- BUY buys and equips in one go; CANCEL, switching tab or closing the garage go back to your ship.
- Menu mode: the BUILD tab is gone and saved modular builds are no longer drawn on ships.
- Menu mode: the parked character is no longer unanchored after the garage camera.
- Tested in Studio: Dart and Gold previews, Gold bought (-25,000, equipped), Spoiler preview then CANCEL.

## Branch menu-ui: living asteroid styles, pass prices, trail row, menu hover art
- New client/RockFx.luau. In races: Magma drips lava with embers and an orange glow; Glacier breathes a cold mist with ice sparkles and a pale blue light; Gold Rush is polished (reflects the sky) with glints; Crystal is see-through glass that reflects the sky, with a cyan light; Candy squishes like jelly (rocks within 260 studs ahead).
- Shop ASTEROIDS cards: animated stand-ins (ViewportFrames can't draw particles or lights): falling lava drops, swirling frost, flashing star glints, a glowing heart inside the Crystal, a soft glow behind Magma / Glacier / Crystal, and the Candy squish.
- Game passes now show their planned Robux price (x2 Credits R$299, VIP R$199, Galaxy Trail R$149, Planets Galaxy R$99) until the real one loads.
- UPGRADES > ENGINE TRAILS: the buttons share the row width, so all 7 fit.
- Main menu: on hover a picture fades in behind each button (PLAY: the Planets sky, GARAGE: your ship, UPGRADES: your ship's engine at full burst, SHOP: a pile of bobbing credits).
- Tested in Studio: shop cards, pass prices, trail row, hover art on all 4 buttons, a Magma race (60 emitters, 30 lights, 60 fps) and a Candy race (rocks squish), no script errors.

## Branch menu-ui: PLAY hover plays a race, GARAGE hover shows paints
- New client/RaceBroadcast.luau: a button-sized version of the old lobby screen's 2D onboard broadcast (indigo tube, rocks rushing in, cyan brackets bending through turns, streaks, two rivals, your ship weaving). It plays behind PLAY on hover, replacing the Planets sky picture.
- GARAGE hover: the 3D ship read as a blob in a 52 px strip, so it's now a row of every paint job's colour chip (with its glow outline) sliding past right of the label.

## Branch menu-ui: one path, crash camera, rank banner, rewards fly in at the menu
- One path (Config.Race.singlePath): no more forks. The fork spots are now decoration on the one track: a stretch of cyan neon frames and a weaving chain of orange boost rings to thread. No signs, no route popups, nothing pulls the ship sideways.
- Crash slow motion was hidden in menu mode: while it played the run was briefly "not running" and the main menu's camera took over (you saw your ship in the bay). The menu camera now waits while you're in a race.
- End of a race (menu mode): no report window. Your rank fills the screen over the race (FIRST! gold, SECOND! silver, THIRD! bronze, 4TH..., DIDN'T FINISH), with circuit, time and place, then a fade back to the main menu, where the credits / trophies earned fly into their pills with the claim animation and a "+1,328" beside the pill. The pills hold their old value during the race so the gain is visible.
- Tested in Studio: rank banner, back to the menu, coins and "+N" fly in. Not seen on screen: a crash (the Rookie field is now so sparse a straight line or held steering never hit a rock).

## Branch menu-ui: longer races, 12 racers, safe saves, phones
- Laps: Rookie 2 to 4 (8,000 m), Comet 2 to 3 (12,720), Nebula 3 to 5 (11,700), Inferno 2 to 4 (11,040). Saved best times are cleared once (Config.Race.version): they were set on shorter races.
- 12 racers (4 new bot names, trophies for 12 places). Start grid in two staggered rows, players at the back with the field ahead of their launch camera. The result shows 4 s after the last real player is done instead of up to 30 s.
- Asteroids doubled (a bit more on the last circuits): a race could be finished without steering.
- Saves: new server/ProfileStore.luau (UpdateAsync + session lock). A profile that fails to load is never saved, so an outage can't wipe progress; two servers can't overwrite each other; the player is told when progress can't be saved.
- Robux receipts: the content and the purchase id are stored in the same save before Roblox is told "granted".
- Phones: drag anywhere to steer, BOOST button, landscape, Roblox's own thumbstick hidden (client/TouchControls.luau).
- Tested in Studio: ProfileStore against a simulated data store (9 checks: lock, release, outage, take-over); autopilot races on every circuit (0 to 2 crashes, 58 to 92 s, 60 fps, before the last density bump); crash slow motion seen on screen. Real saving can't be tested in Studio until API access is on.

## Branch menu-ui: race items, ghost crash, bots that keep up
- Blue "?" rings (rows of 4 across the track, 2 or 3 rows per lap, no rocks around them) give an item; orange rings give speed (now x1.35 on top of the boost, they did nothing while already boosting).
- A casino reel in the bottom right corner rolls for 1.8 s and lands on the item. F, right click or a tap uses it. Five items (Config.Items): HOMING MISSILE (chases the racer ahead), PLASMA BOLT (straight, also blows up rocks), SPACE MINE (dropped behind, also destroys a missile on your tail), NOVA SHIELD, HYPERDRIVE. The further back you are, the stronger the draw.
- server/RaceItems.luau decides the items, the shots and the hits; client/RaceItems.luau draws them (reel, shots, "MISSILE 240 M" warning with a beep that speeds up). Bots use items too, one missile at a time on a real player.
- Crash (free-for-all races): no more slow motion or stop. The ship explodes and flies on at once as a slow ghost (35% speed, passes through rocks) for 3 s (was 4 s stopped), then bursts back to full speed. Missile, bolt and mine hits do the same. Rivals explode and turn ghost too. Team races keep the old crash.
- Bots stay around the leading player (Config.Race.packSpread / packBoost): before, a boosting player was alone in front.
- Phones: menu and circuit cards fit small screens, smaller item slot and names.
- Tested in Studio, autopilot flying through the rings: Rookie 7th, 3 crashes, 62 s; Comet 5th, 3, 92 s; Nebula 4th, 1, 85 s; Inferno 4th, 1, 77 s; 8 to 10 items per race, 60 fps, no script errors. iPhone 7 simulator: menu, steering, BOOST, item tap. Not tested: two real players in one race.

## Branch menu-ui: realistic asteroids that explode
- client/RockMesh.luau carves the shapes at start (GeometryService: blocks cut along random planes, craters scooped out): 7 boulders, 4 faceted, 3 soft. Each asteroid is one resized, turned copy with a real rock material. Classic = Rock / Slate, Glacier = cut ice, Magma = cracked lava, Gold Rush = hammered foil, Crystal = clear facets with a glowing gem inside, Candy = soft lumps. Giant meteorites and the shop cards use the same shapes.
- EditableMesh was tried first: it works in the editor but running games block it unless the experience's "Allow Mesh / Image APIs" setting is on.
- RockFx.shatter: asteroids burst into chunks of their own rock, dust and grit when a ship crashes into them, when a shield smashes them, and when a giant meteorite, missile, bolt or mine (anyone's) touches or explodes next to them.
- The look of a rock no longer changes the random field: every racer has the same one whatever their style.
- Tested in Studio: Rookie on autopilot, 59.6 fps with Classic, 59.5 with Crystal (up to 338 rock parts), 3 and 1 crashes, no script errors.

## Branch menu-ui: ranked / private / train, first-flight tutorial
- PLAY: RANKED (online, trophies), PRIVATE RACE, TRAIN (bots).
- Private race (server/PrivateRaces.luau): create a room, give the 5-letter code, the host picks the circuit and starts. Only the people in the room race: no bots, no trophies. The room stays open after the race. Codes are also in a MemoryStore so a friend on another server is teleported to the host's.
- Tutorial (client/Tutorial.luau) before the menu on the first launch: STEER, BOOST, ROLL (keyboard only), ITEMS, DODGE. Each step waits for the real input. Saved in the profile (`tutorial`); players with earlier runs skip it; HOW TO PLAY starts it again.
- Tested in Studio: tutorial finished with the keyboard and by touch (phone simulator), room created and raced, wrong codes / locked circuits refused, phone layout. Not tested: two real players in a room, and the teleport between servers (only works once published).

## Branch menu-ui: tutorial fades, SKIP, once per account
- Black fades (0.35 s each way) between the menu and the tutorial. On the first launch the loading screen lifts onto black, so the menu is never seen before the tutorial.
- SKIP button (top right). Skipping counts as done.
- Once per account (`tutorial` in the profile). When the profile couldn't be loaded (always in Studio without API access) the tutorial isn't forced; HOW TO PLAY still replays it.
- Tested in Studio: simulated first launch on the phone layout, SKIP by click, replay from HOW TO PLAY, a race starting in the middle of the tutorial. Not tested: the real save between two visits.

## Branch menu-ui: nothing you buy helps you win
- Upgrades removed (head start, extra shield, power-up duration, magnet range) with their window and menu button. Engine trails were already in the SHOP.
- All ships fly the same (Config.Flight, the old Scout numbers: 140 km/s, no shields). They cost credits, and credits can be bought: ships are looks only now.
- VIP: no more shield. A gold "VIP" name in races (it was promised but didn't exist) and 1,000 more credits a day, claimed in FREE GIFTS (Config.VipDaily).
- Starter Pack: one per player (`once`, profile.packs), then shown as OWNED behind the other packs.
- Tested in Studio: pack granted once and shown OWNED, VIP bonus claimed once and refused the second time, upgrade requests refused, Rookie on autopilot with the Nova (140 km/s, 0 shields, 8th of 12, 1 crash, 59.7 fps), VIP name on a simulated rival. Not tested: a real purchase.

## Branch menu-ui: faster launch
- Loading screen: 11.5 s -> 2.9 s in Studio (same test). Gone: 5 s of light warm-up, 1 s of "quiet" downloads, 1.5 s before "ready", and waiting for every sky and sound of the game.
- It now waits for the menu, the player's profile and the pictures of the first screen (3 s at most); the rest downloads in the background. The asteroid shapes are carved meanwhile (the tutorial waits for them).
- Daily missions and the gift badge are sent as soon as the profile is loaded (they could take 5 s).
- Known: the hangar's light still settles a few seconds after the menu opens. Roblox doesn't tell when, hiding it means waiting again.
- Loading tips about the old forks replaced.
- Tested in Studio: normal launch, simulated first launch into the tutorial, then a full race. Not tested: a real phone or a slow connection.

## Branch menu-ui: shop trail preview, real saving, icons
- Fixed: the Galaxy Trail preview in the SHOP showed a ship without its nose, wings and engine (its parts were never put in place).
- Saving checked with Studio's API access on: tutorial skipped, left, came back: still done and not shown again. Not tested yet: credits and purchases between two visits.
- icons/: the game icon and the 9 Robux item icons (512x512), made from the game's own ship, asteroids, coins and sky. Nothing uploaded yet.
- Not seen in the running shop yet: Studio crashed before the trail preview could be checked.

## Branch menu-ui: a real planet in Planets Galaxy
- The old sky was one nebula photo on all six sides: no planet, and a visible edge where the sides met. New sky with a ringed planet (Creator Store 12791284836, free), no edge seen in three directions.
- Game icon and Planets Galaxy icon redone with that planet.
- The shop's trail preview fix was seen working in the running shop.

## Branch menu-ui: the sky you equip shows in your races
- Every circuit forced its own sky, so a bought one was only seen from the hangar and in the tutorial. The equipped sky now replaces the circuit's sky, fog and colour grade in races and in the pre-race show, on your own screen only. With the default sky (Indigo Void) each circuit keeps its own look.
- SHOP > SKYBOX says so on each card.
- Tested in Studio: Planets Galaxy equipped shows in the pre-race show and the race; the default sky keeps Rookie's blue. Credits kept after leaving and coming back (6,499). Not looked at: the other bought skies in a race.
