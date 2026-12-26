# AI Status (Omarchy bar plugin)

An Omarchy shell bar widget that shows real OpenCode status as a small traffic light:

- **Green** — ready
- **Yellow** — waiting for permission/input
- **Red** — working
- **Dim** — status source offline

It reads a local status snapshot published by the companion AI Traffic Light/OpenCode status plugin.

## Install

```bash
git clone https://github.com/HoTWinGs06/omarchy-ai-status.git \
  ~/.config/omarchy/plugins/io.github.hotwings06.ai-status
omarchy-shell shell rescanPlugins
omarchy bar put io.github.hotwings06.ai-status --section right
```

## Usage

- Icon color shows current state.
- Hover for a tooltip with current status/message.
- Left click opens a status card (state, message, sessions/pending counts).
- Right click runs `ai-traffic-light toggle` (show/hide the companion desktop widget, if installed).

## Dependency (status source)

This widget displays status; it does **not** detect OpenCode state by itself.

Install the companion project to provide the local status socket/plugin:
https://github.com/HoTWinGs06/AI-STATUS-WIDGET

The bar widget reads:
- `$AI_TRAFFIC_LIGHT_SOCKET` (if set), otherwise
- `$XDG_RUNTIME_DIR/ai-traffic-light/status.sock`

## Removal

```bash
omarchy bar remove io.github.hotwings06.ai-status
rm -rf ~/.config/omarchy/plugins/io.github.hotwings06.ai-status
omarchy-shell shell rescanPlugins
```

## License

MIT
