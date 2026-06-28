-- widget.luau – Noctalia v5 bar widget for Immich Wallpaper Rotator
-- Shows a photo icon in the bar; click to open/close the popup panel.

local loading = false
local PANEL_ID = "silverluke/immich-wallpaper:menu"

-- ── Initialise ───────────────────────────────────────────────────────────────
function update()
    noctalia.setUpdateInterval(30000)   -- keep alive; no polling needed
    barWidget.setGlyph("photo")
    barWidget.setTooltip("Immich Wallpaper Rotator")
    barWidget.setColor("on_surface")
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
    if event == "loading" then
        applyLoadingState(payload)
    end
end
