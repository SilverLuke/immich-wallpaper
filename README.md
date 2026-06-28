# Noctalia Immich Wallpaper Plugin

A status bar plugin for **Noctalia v5** that puts a photo icon in the bar.
Click it to open a popup menu with quick Immich actions.

## Features

- **Native Immich Integration** – fetches random images directly using the Immich API (no external CLI needed).
- **Bar icon** – a `photo` glyph lives in the bar; spins to a `loader` while the script runs
- **Popup panel** – click the icon to open a floating menu with:
  - **Change Image** – downloads a new random wallpaper and applies it
  - **Open Immich** – opens your Immich instance in the browser
- **IPC bridge** – the panel sends loading-state events back to the bar widget so the icon updates in real time
- **Configurable via Nix** – set your Immich URL and API key directly in your Home Manager configuration, or use the GUI.

## Requirements

- Noctalia ≥ 5.0.0
- Internet connection to your Immich instance.
## Plugin structure

```
noctalia-immich-wallpaper/
├── plugin.toml    ← manifest (widget + panel entries, settings)
├── widget.luau    ← bar icon script (onClick → togglePanel)
├── panel.luau     ← popup menu script (ui.* declarative UI)
└── wallpaper.png  ← plugin icon (optional)
```

## Installation

### With Nix & Home Manager

Add the flake to your inputs and import the module:

```nix
# flake.nix
inputs.noctalia-immich-wallpaper.url = "github:silverluke/noctalia-immich-wallpaper";

# In your home-manager configuration:
imports = [ inputs.noctalia-immich-wallpaper.homeManagerModules.default ];

programs.noctalia.plugins.immich-wallpaper = {
  enable = true;
  url = "https://immich.example.com";
  apiKey = "YOUR_API_KEY"; # Consider using sops-nix instead of hardcoding
};
```

### Manual Installation

1. Link this folder into the Noctalia plugins directory:

   ```bash
   mkdir -p ~/.local/share/noctalia/plugins/
   ln -s ~/Projects/noctalia-immich-wallpaper \
         ~/.local/share/noctalia/plugins/noctalia-immich-wallpaper
   ```

2. In Noctalia Settings → Plugins, enable **Immich Wallpaper Rotator**.

3. Configure your credentials in Settings → Plugins, or via `~/.config/immich-wallpaper/config`, or via environment variables (`IMMICH_URL` / `IMMICH_API_KEY`).

4. Drag the **Immich Wallpaper** bar widget onto your status bar.

## How it works

```
Bar icon (widget.luau)
  └── onClick()
        └── noctalia.togglePanel("silverluke/immich-wallpaper:menu")
              └── panel.luau: onChangeImage()
                    ├── noctalia.http() → fetch random asset ID
                    ├── noctalia.download() → save to ~/.cache/immich-wallpaper/wallpaper.jpg
                    └── noctalia.setWallpaper() → reload wallpaper in Noctalia
```
