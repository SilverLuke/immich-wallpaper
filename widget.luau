-- widget.luau – Noctalia v5 bar widget for Immich Wallpaper Rotator
-- Shows a photo icon in the bar; click to open/close the popup panel.

local loading = false
local PANEL_ID = "silverluke/immich-wallpaper:menu"

local lastWallpaperMode = nil

-- ── Initialise ───────────────────────────────────────────────────────────────
function update()
    noctalia.setUpdateInterval(2000)   -- Poll every 2 seconds for settings change
    
    if loading then
        barWidget.setGlyph("loader-2")
        barWidget.setColor("primary")
        barWidget.setTooltip("Fetching new wallpaper…")
    else
        barWidget.setGlyph("photo")
        barWidget.setColor("on_surface")
        barWidget.setTooltip("Immich Wallpaper Rotator")
    end

    local currentMode = noctalia.getConfig("immich_wallpaper_mode")
    if currentMode and currentMode ~= "" then
        local configPath = noctalia.expandPath("~/.config/noctalia/settings.toml")
        local content = noctalia.readFile(configPath)
        if not content then content = "" end

        -- Check the global fill_mode
        local globalMode = content:match("\n?fill_mode%s*=%s*\"([^\"]+)\"")
        
        -- If it does not match our plugin setting, update it!
        if globalMode ~= currentMode then
            local hasWallpaperSection = content:match("%[wallpaper%]")
            if hasWallpaperSection then
                if globalMode then
                    content = content:gsub("(\n?fill_mode%s*=[^\n]*)", "\nfill_mode = \"" .. currentMode .. "\"")
                else
                    content = content:gsub("(%[wallpaper%])", "%1\nfill_mode = \"" .. currentMode .. "\"")
                end
            else
                content = content .. "\n\n[wallpaper]\nfill_mode = \"" .. currentMode .. "\"\n"
            end
            
            noctalia.writeFile(configPath, content)
            
            -- Tell Noctalia to reload and apply the existing wallpaper
            local cacheDir = noctalia.expandPath("~/.cache/immich-wallpaper")
            noctalia.runAsync(string.format([[bash -c '
                f=$(ls %s/wallpaper_*.jpg 2>/dev/null | head -n 1)
                if [ -n "$f" ]; then
                    noctalia msg config-reload
                    noctalia msg wallpaper-set "$f"
                fi
            ']], cacheDir))
        end
    end
end

-- ── Loading state ─────────────────────────────────────────────────────────────
local function applyLoadingState(value)
    loading = (value == true or value == "true")
    if loading then
        barWidget.setGlyph("loader-2")
        barWidget.setColor("primary")
        barWidget.setTooltip("Fetching new wallpaper…")
    else
        barWidget.setGlyph("photo")
        barWidget.setColor("on_surface")
        barWidget.setTooltip("Immich Wallpaper Rotator")
    end
end

-- Watch shared state safely (noctalia.state may not exist in all alpha builds)
if noctalia.state and noctalia.state.watch then
    noctalia.state.watch("loading", applyLoadingState)
end

-- ── Primary click: toggle the popup panel ────────────────────────────────────
function onClick()
    -- Try the native Lua API first; fall back to CLI IPC if not yet implemented
    if noctalia.togglePanel then
        noctalia.togglePanel(PANEL_ID)
    else
        noctalia.runAsync("noctalia msg panel-toggle " .. PANEL_ID)
    end
end

-- ── IPC (backup channel) ──────────────────────────────────────────────────────
function onIpc(event, payload)
    noctalia.runAsync("echo 'IPC Event: " .. tostring(event) .. " | Payload: " .. tostring(payload) .. "' >> /tmp/noctalia_ipc_debug.log")
    
    if event == "loading" then
        applyLoadingState(payload)
    end
end
