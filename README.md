# Glass pane demo

Terminal panes as glass over a moving backdrop: Apple's Liquid Glass beside a custom Metal shader. For [rootshell #906](https://github.com/kitknox/rootshell/issues/906).

![Liquid Glass on the left, corner shader on the right](demo.gif)

The view is straight down. The focused pane's slab grows 3 pt on each side, its shadow spreads, and it lights its neighbours. The text never scales.

- `Glass.metal`: `glass` is the pane shader (edge bend, frost, shadow, rim light). `backdrop` is only the aquarium.
- `App.swift`: the panes, the spring, and the Liquid Glass version.

`make run` opens the Mac app (macOS 26, Xcode 26 or later). `make sim` builds for the iOS simulator. Click a pane or press `h/j/k/l` to move focus, `1`/`2`/`3` for Liquid Glass, shader or both, and Space for auto-play.

Power use and frame rate have not been measured on a device. MIT licensed.
