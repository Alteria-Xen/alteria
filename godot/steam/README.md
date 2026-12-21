# The Steam edition

The project keeps every card. `make_steam.py` makes a copy of it for Steam without the franchise
versions (the old card art), and GitHub builds both on every change:

| Download | Cards | For |
|---|---|---|
| `Alteria-windows` | all | playing with friends |
| `Alteria-steam-windows` | original characters only | Steam |

In the Steam copy:

- A card with alt art keeps only that art. The original becomes the standard card, with its own name
  and the ability names printed on it. Stats and rules are the same.
- Beheaded (with its weapons) and Sung Jinwoo have no original version, so they are left out.
- Folder names, ids and script text use the original names too.
- Phone Controllers is off, because the phone page is on the public site, which shows every card.
- Online rooms are separate from the normal game, because the cards differ.

The script searches its own result for old names, ids and pictures, and fails if it finds any.

## Making it yourself

```
python3 steam/make_steam.py /tmp/alteria-steam
godot --headless --path /tmp/alteria-steam --import
godot --headless --path /tmp/alteria-steam --export-release "Windows Desktop" /some/folder/Alteria.exe
```

## Adding or changing a card

`edition.json` holds the choices:

- `remove`: cards that are not in the Steam edition.
- `new_art`: cards whose standard art is already original. A card with no alt art must be here or in
  `remove`, or the build stops, so a new franchise card can't slip in.
- `terms`: old ability names and their new names, per card. Add a line when an original card renames an ability.
- `names`, `notes`, `replace_art`, `drop_skins`: a different name, note or picture for one card.
