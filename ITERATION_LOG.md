# Iteration log (Asteroid Rush)

## 2026-11-24: Run 1, first playable version
- Lobby station, main menu (PLAY / HANGAR), client-side flight through procedural asteroid rows with acceleration, mouse or WASD steering and banking, near-miss combos, crystals, shields, 5 zones (Asteroid Belt, Ice Field, Debris Field, Nebula, Inferno) with fog colours, results screen, server-validated rewards, 5 ships (Scout free → Nova 150k), saving, leaderstats.
- Tested: lint + build only. Studio wasn't running and the Studio MCP connection was down, so it hasn't been played yet.

## 2026-11-24: Run 2, first real playtest + boost, power-ups, crash explosion
- **Playtested** (the user played it too: best 1,299 m): flight, near-miss popups, crash → results → server payout all work.
- **Fixed:** asteroids were almost black on black → brighter lighting (Ambient 0.55, Brightness 2, exposure +0.3) and lighter Rock-material asteroids. Rocks spawned on the start position (one run died after 0.3s) → 120-stud clear launch zone.
- **User request:** the ship now **explodes** on a crash: pieces tumble away spinning, a neon fireball grows and fades with a bright flash and smoke, the camera shakes and pulls back (screenshot).
- **New:** BOOST (hold left mouse / Space: 1.5x speed, 1.5x distance credits, wider FOV); power-ups every ~25 rows after 300 m: 🧲 Magnet (crystals pulled from 30 studs), 🫧 Bubble (smash through rocks), ✖2 Double credits, 8s each, shown in the HUD; bonus credits reported with the run (server cap still applies).
