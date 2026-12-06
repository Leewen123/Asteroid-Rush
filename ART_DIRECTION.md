# Asteroid Rush: art direction

References: `reference/` (`ship-lowpoly-red.png`, `ui-arsenal-menu.png`, `ui-free-gifts.png`).

## Mood and tone
Bright, clean, stylized **low-poly arcade**: flat-shaded shapes, no realistic textures, saturated
colours on a deep indigo space, crisp silhouettes outlined by dark trim. It should read instantly
at speed and look like a polished modern Roblox hit: confident and punchy, never gritty. The menus
are clean and sharp like Arsenal (dark panels, white bold type). Rewards and shop popups are
generous and colourful like simulator games (chunky cards, currency pills, claim buttons).

## Colour palette (strict)
| Role | Name | Hex |
|---|---|---|
| Background / space / fog | Deep Indigo | `#26266E` |
| Primary accent: player ship, danger, key calls to action | Racing Red | `#FF2A2A` |
| Secondary accent: neon, canopies, boost, rings, UI highlight | Cyan | `#3FE0F0` |
| Rewards, currency, progress, gold | Orange | `#FFA51F` |
| UI panels, ship trim, outlines, structures | Charcoal | `#1E1F26` |
| Text, decals, stripes | White | `#F4F6FA` |

Only tints and shades of these six are allowed. Asteroids are indigo-grey shades of Deep Indigo
(`#4B4B8F`, `#3A3A78`, `#5E5EA8`). "Good" states use Cyan, rewards use Orange, danger uses Red. No
green, no purple, no pink, no yellow.

## Lighting (Roblox settings)
- **Lobby (mothership): a light, white hub** so everything reads clearly. White walls and floor,
  light grey trim, charcoal only for accents (kiosks, pedestals, signs, crew suits); cyan/red/orange
  neon for guidance. `Ambient = #767884`, `OutdoorAmbient = #8C8E9E`, `Brightness = 2`,
  `ExposureCompensation = -0.15`, `ColorShift_Top = white`; Bloom `Threshold 2.4` (white walls must
  not bloom, only neon). `Technology = Future`, `GlobalShadows = true`, `ClockTime = 14`.
- **Races** keep the deep indigo space look (`Ambient = #2E2E5C`, `OutdoorAmbient = #4A4A8C`,
  Bloom `Threshold 1.4`).
- **Skybox:** stylized deep-indigo starfield (flat colour with sparse stars, no photographic Milky
  Way). The photo galaxies stay as unlockable cosmetic skies, tinted toward indigo by colour
  correction so they don't break the style.
- **Skybox in use:** "Indigo Void" (generated, faces in `reference/sky/`, uploaded as
  `rbxassetid://108326793923304` and siblings). It's the default galaxy; photo galaxies stay as unlocks.
- **No Atmosphere object:** it disables `Lighting.Fog*` and thins out at race altitude. Distance fade
  is classic fog in the sky's horizon colour `#34328C`.
- **Fog** in races: `FogColor = #34328C` (galaxy horizon), start at 45% of the view distance, end at the view
  distance (600). Asteroids fade into indigo, not black.

## Post-processing
- **Bloom:** `Intensity 0.7`, `Size 28`, `Threshold 1.4`. Only Neon and lights glow, so the
  low-poly surfaces stay crisp.
- **ColorCorrection:** `Saturation 0.18`, `Contrast 0.12`, `Brightness 0.02`, `TintColor #F2F0FF`.
  The flat colours pop like the ship reference.
- **SunRays:** off (`Intensity 0`): no sun in deep space, and rays muddy the clean look.
- **DepthOfField:** off in races (readability at speed). On in menus and the garage
  (`FarIntensity 0.35`, `FocusDistance 40`, `InFocusRadius 30`, `NearIntensity 0`) so the ship pops
  and the background softens, like the Arsenal menu.
- **Boost:** extra ColorCorrection pulse (`Saturation +0.15`, `Contrast +0.06`) while boosting.

## Materials and surfaces (enforced by `src/shared/Style.luau`)
- **SmoothPlastic** for nearly everything: hulls, asteroids, structures (flat-shaded low-poly).
- **Neon** only for emissive details: ship stripes and engine glow, rings, crystals, trims, lights.
- **Glass** for canopies (cyan, `Reflectance 0.3`) and the hangar glass wall.
- **Metal** only for small mechanical bits (cradles, rails) in Charcoal.
- **Never:** Rock, Grass, WoodPlanks, DiamondPlate, Foil or other textured materials. They read as
  2010 Roblox next to the references.

## Effects (all palette-coloured)
- **Engine:** white-hot core + Cyan plume (ship glow colour), flares on boost (exists, recolour).
- **Wingtip trails:** `Trail` from both wingtips, White to transparent, `Lifetime 0.06` (the chase cam is 14 studs back), tapering width.
  On boost: Cyan, `Lifetime 0.075`.
- **Speed lines:** thin white streaks in 3D around the ship (exists). On boost, add screen-edge
  streaks (UI) and an FOV punch (+12).
- **Rings:** Cyan neon. Passing one gives a Cyan shockwave ring, a 1 s golden (Orange) aura and a
  short FOV kick.
- **Checkpoints:** every 1,000 m a Cyan arch. On passing: white screen flash at 15%, "CHECKPOINT"
  plus the split time, chime.
- **Crash:** Orange/White fireball, Charcoal debris, red vignette pulse, camera shake 0.6 s.
  Asteroid chunks shatter in indigo shades.
- **Shield hit:** Cyan bubble pop and a short red vignette.

## Camera
- Chase cam behind and above. FOV 70 at cruise, up to 95 at full speed, +12 while boosting,
  eased (never snapping).
- Shake: subtle at top speed (0.05), strong on crash (0.6 s decay), small kick on ring and
  checkpoint.
- Transitions: white flash between cutscene and race (exists), fade to black between race and
  lobby (exists), DOF ramp when opening menus.

## UI
- **Typography:** `GothamBlack` for titles and buttons (uppercase, wide letter spacing on the
  logo), `GothamBold` for body and numbers. No cartoon fonts (LuckiestGuy, FredokaOne).
- **Main menu (Arsenal style):** left column of big dark Charcoal buttons (90% opaque) with an icon
  square on the left and a diagonal light sheen, white uppercase text, Red hover bar.
- **Logo:** "ASTEROID RUSH" in widely spaced GothamBlack with a thin Cyan underline.
- **Top bar (simulator style):** white rounded currency pills (Orange crystal icon + amount + Orange
  "+" button), trophies pill, level badge with a segmented Orange XP bar.
- **Right rail:** square Charcoal icon buttons (Store, Trophies, Galaxy, Hangar).
- **Popups:** white panel, 16 px corners, Charcoal title. Cards in Cyan, Orange and light grey with
  a top-to-bottom gradient. Orange square close button with a white X.
- **Text outline:** 2 px Charcoal stroke on light text over the 3D world; none on dark panels.
- **No emoji in the UI.** Simple glyphs only (▶ ◆ ✕).
- **Motion:** 0.15 s Back-out scale on hover (1.05), 0.08 s squish on press, panels slide and fade
  in over 0.25 s, numbers count up on change.

## Audio
- **Music:** menu = calm synth (kept). Race = driving synthwave, with the electric-guitar layer
  swelling in the final stretch (exists).
- **Engine:** low synth drone, pitch follows speed (exists). Boost = a whoosh layer.
- **UI:** soft click on hover, punchy confirm on press, coin "ding" on rewards, chime on
  checkpoints.
- **Ambience:** crowds near grandstands (exists), quiet hum in the hangar.

## Gameplay and feel: what the references suggest
- **Arsenal:** one-click **DEPLOY**. Getting into the action is instant and the menu is minimal.
  A level with a segmented XP bar is always visible, and cosmetics live in a "Locker".
- **Simulator gifts:** **session retention loops**. Timed free gifts unlock while you play
  ("Leaving resets progress"), with currency pills that link to the shop, daily rewards, codes,
  trails and pets. A constant drip of rewards and badges with counts ("CLAIM GIFT! 3").
- **Ship:** a readable, toy-like hero object. One strong colour, dark trim, a clear canopy, decals.
  Cosmetics feel collectible.
- **Where this game falls short:** the race has no intermediate goals (no checkpoints or splits),
  the lobby menu is crowded and rainbow-coloured, rewards aren't surfaced during a session (no
  timed gifts, no notification badges), and the look mixes realistic rock textures and photo
  skies with cartoon UI.

## Gap analysis (by impact)
| # | Area | Current game | References | Fix (phase) |
|---|---|---|---|---|
| 1 | Asteroids / world look | Realistic brown Rock texture, photo Milky Way, black space | Flat low-poly, deep indigo, crisp | Indigo SmoothPlastic faceted rocks, stylized sky, indigo fog (1, 2, 4) |
| 2 | UI language | Cartoon fonts, rainbow buttons (green, yellow, purple, pink), emoji | Clean Gotham, dark panels, 1-2 accents; colourful only on reward cards | Restyle `Ui.luau` globally, new menu and top bar (6) |
| 3 | Palette discipline | ~15 unrelated colours (yellow pads, cyan glow, wood crates, pink) | 4-6 colours | Strict 6-colour palette everywhere (2) |
| 4 | Lighting / post | Flat ambient, generic bloom, sun rays, no grading | Punchy saturated flat colour, glow only on emissives | Future tech, indigo ambient, tuned bloom, colour correction (1) |
| 5 | Session goals / retention | Results screen only; daily popup | Timed gifts, badges, currency pills, quick deploy | Free Gifts panel, top pills, notification badges (5, 6) |
| 6 | Race pacing feedback | No checkpoints or splits | Constant feedback | Checkpoint arches every 1 km with split times and juice (3, 5) |
| 7 | Ship identity | Modern shapes, but plain white factory colour, no decals | Red hero ship, charcoal trim, cyan canopy, white stripes | Palette factory colours, stripe decals, canopy frame (4) |
| 8 | Lobby materials | Diamond plate, wood crates, yellow pads | Clean surfaces | SmoothPlastic, charcoal/indigo, palette neon (2) |
| 9 | Effects coherence | Mixed colours (yellow sparks, pink) | Palette-coloured VFX | Recolour all VFX to the palette; add trails and boost screen FX (3) |
| 10 | Audio feedback | Some SFX; no UI sounds | Full feedback | UI click and confirm sounds, checkpoint chime (6) |

## Assets that primitives can't do well (options)
- **Stylized indigo skybox:** Creator Store search "stylized space skybox purple", "cartoon space
  skybox", "low poly space sky". Fallback: build one in code from a flat indigo sky with tinted stars.
- **Hero ship mesh like the reference:** mesh generation prompt: *"low-poly arcade spaceship,
  flat-shaded, red main body with charcoal trim edges, cyan glass canopy with black cross frame,
  two forward-swept wing pods with white racing stripes, toy-like, game-ready, under 2k
  triangles"*. Fallback: WedgePart build (Phase 4).
- **Low-poly asteroid meshes:** Creator Store search "low poly rock", "low poly asteroid pack".
  Fallback: faceted clusters of rotated wedges and blocks.
- **UI icons** (crystal, trophy, gift, rocket, gear): Creator Store image search "flat icon pack
  white", or upload simple PNGs. Fallback: Unicode glyphs on coloured squares.
- **Sounds:** UI click ("ui click soft"), confirm ("ui confirm"), checkpoint chime ("racing
  checkpoint"), boost whoosh ("sci-fi whoosh").
