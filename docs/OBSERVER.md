# Playing through the display harness

This Linux development tool runs the normal game at 60 fixed physics ticks per second, drawing selected frames on an isolated X11 display. It is useful when software rendering every frame would make a long expedition impractical. It sends keyboard, gamepad and pointer events and records the screen. There is no console for reading or changing the simulation. A run through this tool does not measure frame rate, audio sync or physical controller feel.

```sh
python3 tools/observer.py open 1280x720
# Replace this with the newly printed directory.
session=/tmp/lf-observer-example
python3 tools/observer.py "$session" 'enter 25'
python3 tools/observer.py "$session" 'enter 600'
python3 tools/observer.py "$session" 'm:160,0 +w 120 -w'
python3 tools/observer.py "$session" exit
```

To continue from a closed session, run `python3 tools/observer.py resume "$session" 1280x720`. Use the new directory printed by this command. The harness copies complete private colony saves, their backups and the matching expedition record directory. This preserves pilot retirement and remaining migration protection. It excludes temporary save envelopes, unrelated files and symbolic links. It keeps the original files, input history and screenshots intact. Choose the intended save from the normal title screen.

Each session starts the Low preset, saves its own inputs and PNG frames and keeps its own profile. Leave the game normally or issue `exit` when finished. In between requests the game is still. Loading, display confirmation timeouts and the audio driver can use wall time. If your terminal disconnects after sending inputs, run `python3 tools/observer.py receive "$session"` once the previous client has exited. This waits for a batch in progress and collects its screenshots without issuing more controls. While a client is connected it alone can collect the result. A second batch cannot replace an uncollected one. If no reply is outstanding, check `inputs.txt` and the numbered screenshots before repeating any inputs.

| Input | Effect |
|---|---|
| `enter`, `escape`, `m`, `f`, `3*down` | A tap or repeated taps, three ticks each |
| `+w 180 -w` | Press, advance three seconds, release |
| `m:86,-30`, `at:460,315` | Relative motion or window point in pixels |
| `lmb`, `rmb`, `wu`, `wd` | Pointer buttons, wheel up and wheel down |
| `at:420,310 +shift lmb -shift` | Shift-click a slot to move a stack. Held modifiers and drag buttons follow the pointer. |
| `pa`, `pb`, `px`, `py`, `plb`, `prb`, `pls`, `prs` | Face, shoulder and stick buttons |
| `pup`, `pleft`, `pdown`, `pright`, `pmenu`, `pview` | D-pad, Menu and View |
| `lx:0.5`, `ly:-1`, `rx:0`, `ry:0`, `lt:0`, `rt:1` | Stick axes and triggers. Return to zero to release |
| `see` | Render now. The last command normally adds a two-tick settle and a picture, except after `see` or `silent` |

The normal batch runner holds the shared rendering lock. During a visual replay it can lend that time to the player between frames. An exclusive file lock guarantees that the replay and this interactive step cannot draw at the same time. Exit, abort and cleanup release the file handle automatically. The player driver, replay utilities and screenshots are excluded from game exports.
