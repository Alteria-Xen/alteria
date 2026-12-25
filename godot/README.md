# Alteria in Godot

The Godot 4.8 version of Alteria. It is being ported from the web version in the repo root,
which keeps working until the switch.

## Playing it

Open this folder in Godot 4.8 and press Play (F5), or grab the Windows build: every pull request
and every change on main that touches `godot/` builds `Alteria.exe` on GitHub (Actions tab, "Godot Windows build", then the
`Alteria-windows` download at the bottom of the run). The zip holds `Alteria.exe` and the
WebRTC library it needs for phones and online play; keep them in the same folder.

### On a phone (Android, no computer needed)

`Alteria.apk` is the whole game as an Android app: vs AI and two players work without internet,
and online play uses the same rooms as the Windows and web versions. With two players on one phone
you pass it back and forth; a cover screen hides each pick, and who picks first alternates so the
phone changes hands once a turn. It needs a 64-bit phone with Android 7 or later.

The "Godot Android build" workflow builds it for every change to `godot/`. An installed app can only
be updated by an APK signed with the same key, so add these repository secrets to sign every build
with yours: `ANDROID_KEYSTORE_BASE64` (the keystore file in base64, key alias `alteria`) and
`ANDROID_KEYSTORE_PASSWORD`. Without them each build gets a throwaway key, and you have to uninstall
the old app before installing a new one. Raise `version/code` in `export_presets.cfg` for a release.

`ui/phone.gd` switches the screens to the portrait touch layout (`Phone.on`). To see it on a
computer: `godot --path . --resolution 540x1200 -- --phone`.

### On a computer

Modes: two players on one keyboard (P1 `A S D F` plus `1`-`6`, P2 `J K L ;` plus `7`-`=`,
picks stay hidden until both lock in), vs AI, and vs AI (easy). `Space` or `Enter` moves on
after a reveal.

Phone controllers: the game shows a QR code and a room code. Each player scans it, which opens
the phone page of the web version (`pad.html` on the public site), picks a character there and
plays moves in secret on the phone. The phones connect straight to the game (peer-to-peer
through the free PeerJS server, the same way as the web version), so no accounts are needed.

Online with a friend: one player creates a room and sends the code (there is a button that copies
an invite message; pasting that message on the other computer fills in the code), the other joins
with it. It uses the same rooms and messages as the web version, so a Windows player and a browser
player can play each other. The host puts every action in order and both games run them with the
same random seed (`net/online.gd`); `tests/online_run.gd` plays two copies against each other and
prints a hash of each battle log so you can check they match.

The network code lives in `net/`: `peer_link.gd` and `peer_conn.gd` (a PeerJS-compatible
peer using WebRTC from `addons/webrtc_native`), `binary_pack.gd` (the PeerJS message format),
`qr.gd` (QR codes) and `couch_host.gd` (the phone-controller room, the same messages as
`js/couch.js`) and `online.gd` (online rooms, like `js/net.js`). `tests/net/README.md` explains how to test phones without the internet.

The screens live in `ui/`: `main.gd` (switches screens and the card zoom), `menu_screen.gd`,
`select_screen.gd`, `battle_screen.gd`, `couch_screen.gd` (the phone lobby), `online_screen.gd` (create or join a room), `card_view.gd` (a card picture, or a drawn card for
characters without art, with foil and tilt from `card_foil.gdshader`), `hp_bar.gd`, `style.gd`
(colours, fonts), `gold_button.gd` (the big menu buttons), `arena.gd` with `background.gdshader`
(the animated vault behind every screen), `d20.gd` (the dodge roll), `element_aura.gd` (the card
maker's element auras: flames, water flow, frost, lightning, poison mist, light rays, dark smoke) and `fx.gd` (shared animations: fly-ins, pops,
shakes, flashes and hit bursts).

## Characters

Every card has its own folder in `characters/`:

- `card.json`: the printed numbers and text. Change balance here.
  - `hp`, `armor`, `block` (block cooldown in turns; `null` or left out = can't block), `block_uses`
  - `dodge`: `{"chance": 0.3}`, `{"count": 3}` (guaranteed dodges) or `{"cd": 2}` (guaranteed dodge on a cooldown)
  - `R`, `P`, `S`: Rock, Paper and Scissors damage
  - `class`, `element`, `text`
  - `frost`: which attacks apply Frost for Ice cards, like `"RPS"`
  - `chaos: true`: the card has the Chaos symbol (nobody can get Holy or Blacken while it is in play)
  - `form: true`: a transformation, weapon or spirit of another card, not pickable on its own
  - `hidden: true`: kept in the data but not on the select screen
  - `art`: the art file in the same folder; `skins`: alternate art (`name`, `art`, optional `label`).
    Alt art changes only the name and picture, never the stats.
- `ability.gd`: what the card's abilities do (left out for cards with only plain stats). It extends
  `Ability` (see `engine/ability.gd` for every hook it can override).
- `art.jpg`, `alt.jpg`...: the art.

`characters/order.json` is the order of the select screen.

### Adding a character

1. Copy a folder with plain stats (for example `characters/serh`), rename it to the new id, and edit
   `card.json` and the art.
2. Add the id to `characters/order.json`.
3. If it has abilities, write them in `ability.gd`. Shared code for card families lives in
   `characters/_shared/` and in the family's first card (`characters/erza/erza_base.gd`).

## Engine

- `engine/game.gd`: turns, clashes, damage, dodges, statuses, the AI.
- `engine/fighter.gd`: one player's character (HP, statuses, cooldowns).
- `engine/ability.gd`: the base class for abilities. `engine/ability_layer.gd` and
  `engine/borrow_layer.gd`: abilities layered on top of others (Kirby, Megaman, Toga).
- `engine/solver.gd`: the AI's move mixer. `engine/rng.gd`: the seeded random numbers.

## Checking it plays like the web version

`tests/parity.sh` plays the same seeded matches (AI vs AI, random human vs random human, and
random human vs AI) with both versions and compares every log line. It needs `node` and Godot.

```
GODOT=/path/to/godot tests/parity.sh 2
```

`tests/ui_smoke.gd` plays whole games through the battle screen with random clicks, to catch
script errors in the screens:

```
godot --headless --path . -s tests/ui_smoke.gd -- 20 1 pvp   # games, seed, mode (pvp/ai/aieasy)
```

Add `--phone` at the end to play them on the phone layout. `tests/phone_touch.gd` goes through the
phone screens with real taps and drags and saves pictures (needs a display):

```
godot --path . -s tests/phone_touch.gd -- <out dir> --phone
```

`tests/screenshots.gd` saves pictures of the menu, select and battle screens (needs a display).
