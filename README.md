# Alteria The Game

Play it at **https://alteria-xen.github.io/alteria/** (no account or sign-in needed).

Modes: two players on one keyboard, vs AI, **Phone Controllers** (the main screen shows a QR code; both players scan it, pick characters and moves on their phones, and the fight plays on the main screen), and **Online With A Friend** (room code, two devices).

To play offline, open `index.html` in a browser (double-click works). Online play and phone controllers need an internet connection.

## Files
- `js/cards.js`: every card's printed numbers (HP, armor, block cooldown, dodge, Rock/Paper/Scissors, ability text, image). Change numbers here.
- `js/chars.js`: ability code, one class per card, ported from `balance/simulator/chars.py`.
- `js/engine.js`: turn resolution, damage, dodges, statuses, and the AI (ported from `engine.py`).
- `js/ui.js`: the screens and keyboard controls.
- `js/net.js`: Online With A Friend. Inside Claude it uses Claude's room; everywhere else it uses PeerJS (free, peer-to-peer, no accounts).
- `js/couch.js`: Phone Controllers, main-screen side. `pad.html` + `js/pad.js` + `css/pad.css`: the phone controller page.
- `js/vendor/`: PeerJS 1.5.5 and qrcode-generator 2.0.4 (both MIT), kept here so the site has no outside script dependencies.
- `js/skins.js`: alternate art. Each card id maps to the alt card's name and image; picking the alt art changes only the name and picture, never the stats.
- `img/`: card art, resized from the project's PNGs (`v9-<id>.jpg` standard, `alt-<id>.jpg` alternate).

## Adding a character
1. Add an entry to `CARDS` in `js/cards.js` (copy an existing one). Put the art in `img/` as a .jpg and set `img` to its file name without `.jpg`. Leave `img` out to get a generated text card.
   Add `chaos: true` to a card that has the Chaos symbol. Add `hidden: true` to keep a card's data but take it off the select screen (Beheaded and Sung Jinwoo are hidden this way).
   For alt art, add a line to `js/skins.js`.
   Set `elem: "Ice"` to give a card the Ice element: its hits apply Frost automatically (handled in `Game.iceHit` in `js/engine.js`), no extra code needed.
2. If it only has plain stats, you're done. Otherwise add a class in `js/chars.js` that overrides the hooks it needs (`on_win`, `temp_bonus`, `end_turn`, `choices`/`choose` for optional decisions, and so on) and register it in `CHAR_CLASSES` at the bottom.

## Desktop preview (Windows)
The `desktop/` folder wraps the same game files in an Electron window (no browser bars, F11 or Alt+Enter for fullscreen). Nothing in the website changes.
- Download: the **Desktop preview** release at https://github.com/Alteria-Xen/alteria/releases/tag/desktop-preview has `Alteria-Preview.exe` (no install, just run it). It is rebuilt automatically by `.github/workflows/desktop-preview.yml` whenever the game changes on `main`, or by hand from the Actions tab (Run workflow).
- Windows SmartScreen may warn because the file isn't signed: click More info, then Run anyway.
- To run it from the repo instead: `cd desktop && npm install && npm start`.

## Publishing updates
The public site is GitHub Pages from the `main` branch of https://github.com/Alteria-Xen/alteria. Any change pushed to `main` goes live within a minute or two. After changing the game, copy the changed files into the repo and push (the project's `game/` folder is the same layout as the repo).
