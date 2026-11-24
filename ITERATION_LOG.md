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
