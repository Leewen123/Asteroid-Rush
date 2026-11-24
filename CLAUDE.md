# my-game-2: Asteroid Rush

Fast reflex game in space (inspired by the One Eagle Rising flash game, own design): your ship flies forward on its own and keeps speeding up; steer with the mouse (or WASD) through an asteroid field. Near misses build combos, crystals and distance pay credits, credits buy ships in the hangar.

## Architecture (Rojo, Luau)
- `src/shared`: `Config` (ships, run tuning, zones), `Remotes` (one RemoteFunction `Request`), `Format`.
- `src/server/Services`: `DataService` (DataStore `SpaceData_v1`: credits, ships, ship, best, runs, crystals → attributes + leaderstats), `LobbyService` (station deck, sign, starry sky), `GameService` (`Request` actions: `StartRun`, `EndRun` result validated against ship max speed × time, `Ship` buy/select).
- `src/client/Controllers`: `FlightController` (the run, fully client-side for instant response: rows of rocks spawned ahead and removed behind, sphere collisions, near misses, shields, zones every 2,500 studs, FOV/camera), `UiController` (menu, hangar, HUD, popups, results).
- Runs happen at `Config.Run.origin` (y=5000) far above the lobby; the character is anchored in the lobby meanwhile.

## Rules
- Before finishing a change: `selene src && stylua src && rojo build -o /tmp/check2.rbxl`.
- Log every loop run in `ITERATION_LOG.md`; commit and push.
