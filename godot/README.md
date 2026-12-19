# Alteria in Godot

The Godot 4.8 version of Alteria. It is being ported from the web version in the repo root,
which keeps working until the switch. This first part is the rules and the cards; the screens
come next.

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
