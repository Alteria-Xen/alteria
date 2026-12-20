# Testing phone controllers without the internet

1. A local PeerJS server: `npm i peer@1 express` in a scratch folder, then `node peer_server.js` (port 9000).
2. Serve the web game from the repo root: `python3 -m http.server 8000`.
3. Run the game with `--peer=localhost:9000` after `--`, for example
   `godot --path . -s tests/couch_host_run.gd -- /tmp/couch 200 --peer=localhost:9000`.
   The room's QR link then points phones at the local server too.
4. Two fake phones (Playwright Chromium) join, pick and play random moves:
   `node phones.js /tmp/couch/code.txt /tmp/couch` (they open http://localhost:8000/pad.html).

# Testing online play

Two copies of the game play each other with random inputs and print a hash of each battle
log; the lines must match:

    godot --path . -s tests/online_run.gd -- host /tmp/on 3 1 --peer=localhost:9000
    godot --path . -s tests/online_run.gd -- guest /tmp/on 3 1 --peer=localhost:9000

Against the web game: `node web_guest.js /tmp/on/code.txt` joins a Godot host from the
browser version, and `node web_host.js /tmp/on/code.txt` hosts in the browser for a Godot guest.
