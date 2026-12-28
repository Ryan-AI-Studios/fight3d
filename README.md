# Fight3D

A 3D weapon fighting game in early development, built with [Godot](https://godotengine.org) 4.8. `Fight3D` is a working title.

This repository holds the game code and simple stand-in art. It is public so its tests can run in the open.

**All rights reserved.** Public access grants no permission to use the code, characters or other material. See the [notice](LICENSE). Third-party tools keep their own licenses.

## Play on Windows

Run the setup line below once, then double-click `Play.cmd`.

`Play-DirectInput.cmd` starts the game with the older Windows controller route, for that launch only. Use it when `Play.cmd` does not hear a controller at all.

Controls opens with Escape or the controller's Menu button. Its Controller check shows the controller's name, route, triggers, sticks and buttons. Choose Test mode to press buttons without changing anything.

## Run the checks

You need [Node](https://nodejs.org) 26 on Windows or Linux (x64). No packages are installed.

```sh
node tools/verify.mjs --setup   # first time: downloads the pinned Godot into .local/
node tools/verify.mjs           # afterwards
```

It checks the sources, imports the project, runs the headless tests and starts the main scene. To play with the editor, open `godot/project.godot` with Godot 4.8.

`node tools/review-pr.mjs NUMBER` asks another AI model for a second opinion on a pull request. It only prints and saves the answer, under `.local/reviews/`.
