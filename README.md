
# MastermindCLI (Swift Terminal)

A simple terminal Mastermind game client for the API at `https://mastermind.darkube.app`.

## Build & Run

Requirements: Swift 5.7+ (macOS 12+)

```bash
cd MastermindCLI
swift build -c release
./.build/release/mastermind
```

Or run in debug:

```bash
swift run
```

## Commands

- Enter a 4-digit guess using digits 1–6, e.g. `1234`.
- `new` → start a new game (deletes current on server).
- `del` → delete current game.
- `exit` → quit.

## Notes

- Uses async/await `URLSession` to call endpoints:
  - `POST /game` to create game and get `game_id`
  - `POST /guess` with `{ "game_id", "guess" }` to get `{ "black", "white" }`
  - `DELETE /game/{gameID}` to end game
- Handles common errors and prints friendly messages in Persian (Farsi).
