-- widget.luau – Noctalia v5 bar widget for Immich Wallpaper Rotator
-- Shows a photo icon in the bar; click to open/close the popup panel.

local loading = false
local PANEL_ID = "silverluke/immich-wallpaper:menu"

local lastWallpaperMode = nil
local lastWallpaperChangeTime = 0
local hasHandledStartup = false

-- ── Config resolution ────────────────────────────────────────────────────────
local function resolveConfig()
    local url = noctalia.getConfig("immich_url") or ""
    local key = noctalia.getConfig("immich_key") or ""

    if url == "" then url = noctalia.getenv("IMMICH_URL") or "" end
    if key == "" then key = noctalia.getenv("IMMICH_API_KEY") or "" end

    if url == "" or key == "" then
        local cfgFile = noctalia.expandPath("~/.config/immich-wallpaper/config")
        local content = noctalia.readFile(cfgFile)
        if content then
            for line in content:gmatch("[^\r\n]+") do
                local k, v = line:match("^%s*([%w_]+)%s*=%s*['\"]?([^'\"]*)['\"]?%s*$")
                if k == "IMMICH_URL"     and url == "" then url = v or "" end
                if k == "IMMICH_API_KEY" and key == "" then key = v or "" end
            end
        end
    end

    if url == "" then
        local s = noctalia.readFile("/run/secrets/immich-url")
        if s then url = s:match("^%s*(.-)%s*$") or "" end
    end
    if key == "" then
        local s = noctalia.readFile("/run/secrets/immich-api-key")
        if s then key = s:match("^%s*(.-)%s*$") or "" end
    end

    url = url:gsub("/$", "")
    if url ~= "" and not url:match("/api$") then url = url .. "/api" end

    return url, key
end

local CACHE_DIR = noctalia.expandPath("~/.cache/immich-wallpaper")
noctalia.runAsync("mkdir -p " .. CACHE_DIR)

local function isPaused()
    local stateFile = CACHE_DIR .. "/pause_state"
    local content = noctalia.readFile(stateFile)
    return content and content:match("true") ~= nil
end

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

local function fetchNewImage()
    if loading then return end

    local url, apiKey = resolveConfig()
    if url == "" or apiKey == "" then return end

    if noctalia.state and noctalia.state.set then
        noctalia.state.set("loading", true)
    else
        applyLoadingState(true)
    end

    noctalia.http({
        url     = url .. "/search/random",
        method  = "POST",
        body    = '{"size":1,"type":"IMAGE"}',
        headers = {
            "Accept: application/json",
            "Content-Type: application/json",
            "x-api-key: " .. apiKey,
        },
    }, function(resp)
        if not resp.ok then
            if noctalia.state and noctalia.state.set then noctalia.state.set("loading", false) else applyLoadingState(false) end
            return
        end

        local data, _ = noctalia.json.decode(resp.body)
        if not data or type(data) ~= "table" or #data == 0 then
            if noctalia.state and noctalia.state.set then noctalia.state.set("loading", false) else applyLoadingState(false) end
            return
        end

        local assetId = data[1].id
        if not assetId then
            if noctalia.state and noctalia.state.set then noctalia.state.set("loading", false) else applyLoadingState(false) end
            return
        end

        noctalia.http({
            url     = url .. "/assets/" .. assetId,
            method  = "GET",
            headers = {
                "Accept: application/json",
                "x-api-key: " .. apiKey,
            },
        }, function(assetResp)
            local fullData = data[1]
            if assetResp.ok then
                local parsed, _ = noctalia.json.decode(assetResp.body)
                if parsed and type(parsed) == "table" then
                    fullData = parsed
                end
            end

            local metaJson = noctalia.json.encode(fullData)
            if metaJson then
                noctalia.writeFile(CACHE_DIR .. "/metadata.json", metaJson)
            end

            local downloadUrl = url .. "/assets/" .. assetId
                             .. "/original?apiKey=" .. noctalia.string.urlEncode(apiKey)

            noctalia.runAsync("mkdir -p " .. CACHE_DIR)
            
            local uniquePath = CACHE_DIR .. "/wallpaper_" .. assetId .. ".jpg"

            noctalia.download(downloadUrl, uniquePath, function(ok)
                if ok then
                    local mode = noctalia.getConfig("immich_wallpaper_mode")
                    if not mode or mode == "" then mode = "crop" end

                    noctalia.runAsync(string.format([[bash -c '
                        noctalia msg config-reload
                        sleep 0.2
                        noctalia msg wallpaper-set %s
                        echo "%d" > %s/last_change_time
                    ']], uniquePath, os.time(), CACHE_DIR))
                    
                    noctalia.runAsync("find " .. CACHE_DIR .. " -name 'wallpaper_*.jpg' ! -name 'wallpaper_" .. assetId .. ".jpg' -delete")
                end

                if noctalia.state and noctalia.state.set then noctalia.state.set("loading", false) else applyLoadingState(false) end
            end)
        end)
    end)
end

local isFirstRun = true

-- ── Initialise ───────────────────────────────────────────────────────────────
function update()
    noctalia.setUpdateInterval(2000)   -- Poll every 2 seconds for settings change
    
    if isFirstRun then
        isFirstRun = false
        local pidStr = noctalia.readFile(CACHE_DIR .. "/unlock_listener.pid")
        if pidStr and pidStr ~= "" then
            local pid = tonumber(pidStr:match("%d+"))
            if pid then
                noctalia.runAsync(string.format([[bash -c '
                    PID="%d"
                    if ! kill -0 "$PID" 2>/dev/null; then
                        rm -f %s/unlock_listener.pid
                    fi
                ']], pid, CACHE_DIR))
            else
                noctalia.runAsync("rm -f " .. CACHE_DIR .. "/unlock_listener.pid")
            end
        end
    end
    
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
                    sleep 0.2
                    noctalia msg wallpaper-set "$f"
                fi
            ']], cacheDir))
        end
    end

    local lastChangeStr = noctalia.readFile(CACHE_DIR .. "/last_change_time")
    if lastChangeStr and lastChangeStr ~= "" then
        local t = tonumber(lastChangeStr:match("%d+"))
        if t and t > lastWallpaperChangeTime then
            lastWallpaperChangeTime = t
        end
    end

    -- Check trigger for automatic image changing
    local trigger = noctalia.getConfig("immich_rotation_trigger") or "manual"

    if trigger == "startup" then
        if not hasHandledStartup then
            hasHandledStartup = true
            lastWallpaperChangeTime = os.time()
            if not isPaused() then
                fetchNewImage()
            end
        end
    elseif trigger == "hourly" or trigger == "daily" then
        local intervalSeconds = (trigger == "hourly") and 3600 or 86400
        local now = os.time()
        if lastWallpaperChangeTime == 0 then
            lastWallpaperChangeTime = now
        elseif now - lastWallpaperChangeTime >= intervalSeconds then
            lastWallpaperChangeTime = now
            if not isPaused() then
                fetchNewImage()
            end
        end
    else
        lastWallpaperChangeTime = 0
    end

    -- Check lock/unlock triggers
    local rotateOnLockStr = noctalia.getConfig("immich_rotate_on_lock")
    local rotateOnLock = (rotateOnLockStr == "true" or rotateOnLockStr == true)

    if rotateOnLock then
        local pidStr = noctalia.readFile(CACHE_DIR .. "/unlock_listener.pid")
        if not pidStr or pidStr == "" then
            noctalia.runAsync(string.format([[bash -c '
                dbus-monitor --session "type='\''signal'\'',interface='\''org.freedesktop.ScreenSaver'\'',member='\''ActiveChanged'\''" | while read -r line; do
                    if echo "$line" | grep -q "boolean false"; then
                        touch %s/unlock_flag
                    fi
                done &
                echo $! > %s/unlock_listener.pid
            ']], CACHE_DIR, CACHE_DIR))
        end
        
        local flagContent = noctalia.readFile(CACHE_DIR .. "/unlock_flag")
        if flagContent then
            noctalia.runAsync("rm -f " .. CACHE_DIR .. "/unlock_flag")
            if not isPaused() then
                -- reset timer so we don't fetch twice if hourly is about to trigger
                lastWallpaperChangeTime = os.time()
                fetchNewImage()
            end
        end
    else
        local pidStr = noctalia.readFile(CACHE_DIR .. "/unlock_listener.pid")
        if pidStr and pidStr ~= "" then
            noctalia.runAsync("pkill -P " .. pidStr .. " 2>/dev/null; kill " .. pidStr .. " 2>/dev/null; rm -f " .. CACHE_DIR .. "/unlock_listener.pid")
        end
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
