# nudge

A tiny menu bar break reminder for macOS. Every 25 minutes it shows a small
window reminding you to move and change posture, with a 25-second countdown.
Then it gets out of the way.

## Security and privacy

Written so it can be reviewed quickly: two source files in `src/`, no
third-party code.

- **Network:** no networking code.
- **Files:** the code reads and writes no files, and saves no settings or logs.
- **Permissions:** requests no macOS privacy permissions, such as Accessibility
  or Screen Recording.
- **What it watches:** only the clock, and macOS notices that the display went to
  sleep or woke up. It doesn't track keyboard, mouse or other apps.
- **Sleep:** never keeps the Mac or display awake.
- **Focus:** the popup doesn't take keyboard focus from the app you're using.

It is an ordinary program, not a sandboxed or notarized app. You build it from
source on the Mac that will run it.

## Install

You need Apple's Command Line Tools (`xcode-select --install`). Full Xcode isn't
required.

From this folder:

```sh
make install
```

This builds nudge and copies it to `~/.local/bin/nudge`.

To start it with one word, add this to `~/.zshrc`, then open a new terminal:

```sh
nudge() {
  if pgrep -xq nudge; then
    echo "nudge is already running"
  else
    ~/.local/bin/nudge &>/dev/null &!
    echo "nudge started"
  fi
}
```

You can close the terminal afterwards. Nudge keeps running until you quit it, log
out or restart.

## Use

Click 🧘 in the menu bar to take a break now, pause, restart the countdown or
quit. The icon changes to ⏸ while paused.

- **No icon?** A menu bar manager such as Bartender may be hiding it.
- **Sharing your screen?** Pause first, or the popup may be visible.
- **After sleep:** you get a fresh 25 minutes when the display wakes. A pause
  still ends at its original time.
- **Pause until tomorrow** ends at 8 AM on the next calendar day. If you choose
  it after midnight, it skips the day that just began.

## Change the timing or message

Edit `Config` at the top of `src/main.swift`, quit nudge, run `make install`, and
start it again.

## Tests

```sh
make test
```

The timing rules are in `src/Schedule.swift`, separate from the menu and popup in
`src/main.swift`, so the tests use a pretend clock and finish right away. They're
a plain Swift program because XCTest needs full Xcode.

Check these by hand after changing the popup:

- It appears over other apps, including full-screen ones.
- Typing in another app isn't interrupted when it appears.
- `pmset -g assertions` doesn't list nudge.
- It doesn't appear on the lock screen or keep an external monitor lit, including
  with the lid closed.

## Uninstall

Quit nudge, delete `~/.local/bin/nudge`, and remove the function from `~/.zshrc`.

## License

[MIT](LICENSE)
