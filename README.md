# Noctalia Immich Wallpaper Plugin

A status bar plugin for **Noctalia v5** that puts a photo icon in the bar.
Click it to open a popup menu with quick Immich actions.

## Features

- **Bar icon** – a `photo` glyph lives in the bar; spins to a `loader` while the script runs
- **Popup panel** – click the icon to open a floating menu with:
  - **Change Image** – runs `immich-wallpaper` and shows a loading state
  - **Open Immich** – opens your Immich instance in the browser
- **IPC bridge** – the panel sends loading-state events back to the bar widget so the icon updates in real time
- **Configurable** – set your Immich URL and API key in *Settings → Plugins*

## Requirements

- Noctalia ≥ 5.0.0
- [`immich-wallpaper`](https://github.com/silverluke/immich-wallpaper) CLI on your `$PATH`

## Plugin structure

```
noctalia-immich-wallpaper/
├── plugin.toml    ← manifest (widget + panel entries, settings)
├── widget.luau    ← bar icon script (onClick → togglePanel)
├── panel.luau     ← popup menu script (ui.* declarative UI)
└── wallpaper.png  ← plugin icon (optional)
```

## Installation

1. Link this folder into the Noctalia plugins directory:

   ```bash
   mkdir -p ~/.local/share/noctalia/plugins/
   ln -s ~/Projects/noctalia-immich-wallpaper \
         ~/.local/share/noctalia/plugins/noctalia-immich-wallpaper
   ```

2. In Noctalia Settings → Plugins, enable **Immich Wallpaper Rotator**.

3. Go to the plugin settings (gear icon) and set:
   - **Immich URL** – e.g. `https://immich.example.com`
   - **Immich API Key** – your API key (optional, for future use)

4. Drag the **Immich Wallpaper** bar widget onto your status bar.

5. Click the icon to open the popup and choose an action.

## How it works

```
Bar icon (widget.luau)
  └── onClick()
        └── noctalia.togglePanel("silverluke/immich-wallpaper:menu")
              └── panel.luau: onOpen()
                    ├── "Change Image" → noctalia.exec({"immich-wallpaper"}, callback)
                    │     └── callback → noctalia.ipc(":bar", "loading", "false")
                    └── "Open Immich"  → noctalia.exec({"xdg-open", url})
```
