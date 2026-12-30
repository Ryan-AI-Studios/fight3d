# Fight3D

A 3D weapon fighting game in early development, built with [Godot](https://godotengine.org) 4.8. `Fight3D` is a working title.

This repository holds the game code and simple stand-in art. It is public so its tests can run in the open.

**All rights reserved.** Public access grants no permission to use the code, characters or other material. See the [notice](LICENSE). Third-party tools keep their own licenses.

## Play on Windows

Run the setup line below once, then double-click `Play.cmd`.

`Play-DirectInput.cmd` starts the game with the older Windows controller route, for that launch only. Use it when `Play.cmd` does not hear a controller at all.

The game opens on the main menu: Two Players, Against the Computer (Easy, Normal or Hard), Free Practice and Quit. In the one-player modes whoever chose the mode is player 1 and has the whole keyboard.

In Free Practice, Escape or Menu opens the practice menu. View or 1 resets (hold a direction to start at a wall), the right stick click or 2 records the dummy, and the left stick click or 3 plays the recording.

Controls opens with Escape or the controller's Menu button. Its Controller check shows the controller's name, route, triggers, sticks and buttons. Choose Test mode to press buttons without changing anything.

## Change a number

Each fighter's own numbers are in `godot/data/fighters/<name>.json`: `health` (100 to 5000), and percentages of the shared values for damage, walking, dashing, running, jump height and jump length. A percentage is a whole number from 50 to 200; 100 changes nothing. Far from 100 the steps look hurried or lazy; 90 to 110 looks natural.

`damage_percent` changes only how much health a hit takes. Whether a move counts as heavy, with its longer freeze and bigger push, still follows the damage written for the move in `godot/data/moves/<name>.json`.

### The balance table

On Windows, double-click `balance-open.cmd`: it writes every fighter's and move's numbers to two tables and opens them. Change the numbers, save as CSV, then double-click `balance-save.cmd`. It says what changed, or why nothing was written. `node tools/balance.mjs out` and `in` do the same elsewhere.

"Frames" are sixtieths of a second. "Frames before it hits" counts only those before the first one that can hit, so before, can hit and after add up to the whole move. The advantage if a move hits is a number of frames or one of `knockdown`, `launch`, `push_back`, `runs_past` and `heavy`. In Free Practice the menu's "Load numbers again" takes them at once and starts the practice over, or says why it cannot; matches take them when the game is started again.

A new reach for one of Itsuki's sword moves also works out how his arms hold the sword through it, which takes a moment and needs the private art.

For builders: the exact-number tests also play with a frozen copy of the sword's turns. After a meant change to the numbers or the turns, `node tools/balance.mjs freeze` refreshes the copy and says what differed.

The exact-number tests play with a frozen copy of the data in `godot/tests/frozen/`, so changing a number breaks none of them.

## Run the checks

You need [Node](https://nodejs.org) 26 on Windows or Linux (x64). No packages are installed.

```sh
node tools/verify.mjs --setup   # first time: downloads the pinned Godot into .local/
node tools/verify.mjs           # afterwards
```

It checks the sources, imports the project, runs the headless tests and starts the main scene. To play with the editor, open `godot/project.godot` with Godot 4.8.

To start one mode directly, add `-- --mode=two|computer|practice --level=easy|normal|hard` to the Godot command. The long measurement of the computer opponent is `godot --headless --path godot --script res://tests/measure_computer.gd -- 100`, which takes several minutes.

`node tools/review-pr.mjs NUMBER` asks another AI model for a second opinion on a pull request. It only prints and saves the answer, under `.local/reviews/`.
