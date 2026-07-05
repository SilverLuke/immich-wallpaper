-- panel.luau – Noctalia v5 popup panel for Immich Wallpaper Rotator
-- Implements full Immich API integration natively – no external script needed.

local loading = false
local currentAssetId = nil
local currentMetadata = nil

-- ── Config resolution (priority order) ───────────────────────────────────────
-- 1. Plugin GUI settings  (Settings → Plugins)
-- 2. Environment variables (IMMICH_URL / IMMICH_API_KEY)
-- 3. Config file           (~/.config/immich-wallpaper/config, KEY='VALUE' pairs)
-- 4. SOPS / agenix secrets (/run/secrets/immich-{url,api-key})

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
                local k, v = line:match("^([%w_]+)=['\"]?([^'\"]*)['\"]?$")
                if k == "IMMICH_URL"     and url == "" then url = v or "" end
                if k == "IMMICH_API_KEY" and key == "" then key = v or "" end
            end
        end
    end

    if url == "" then
        local s = noctalia.readFile("/run/secrets/immich-url")
        if s then url = s:gsub("%s+$", "") end
    end
    if key == "" then
        local s = noctalia.readFile("/run/secrets/immich-api-key")
        if s then key = s:gsub("%s+$", "") end
    end

    -- Normalise: strip trailing slash, ensure /api suffix
    url = url:gsub("/$", "")
    if url ~= "" and not url:match("/api$") then url = url .. "/api" end

    return url, key
end

-- ── Helpers ───────────────────────────────────────────────────────────────────

local CACHE_DIR = noctalia.expandPath("~/.cache/immich-wallpaper")

local function isPaused()
    local stateFile = CACHE_DIR .. "/pause_state"
    local content = noctalia.readFile(stateFile)
    return content and content:match("true") ~= nil
end

local function setPaused(paused)
    local stateFile = CACHE_DIR .. "/pause_state"
    noctalia.writeFile(stateFile, tostring(paused))
end

local function notifyBar(isLoading)
    if noctalia.state and noctalia.state.set then
        noctalia.state.set("loading", isLoading)
    end
end

local function setLoading(state)
    loading = state
    notifyBar(state)
end

local function render()
    local children = {}

    -- Header
    table.insert(children, ui.row({ align = "center", justify = "space_between" }, {
        ui.row({ align = "center", gap = 8 }, {
            ui.glyph({ name = "photo", size = 18, color = "primary" }),
            ui.label({
                text       = "Immich Wallpaper",
                fontSize   = 14,
                fontWeight = "bold",
                color      = "on_surface",
            }),
        }),
        ui.button({
            glyph   = "x",
            variant = "ghost",
            onClick = "onCloseClicked",
        }),
    }))

    table.insert(children, ui.separator({}))

    local bodyRow = {}

    -- Left Column: Actions
    local actionButtons = {
        ui.button({
            text    = loading and "Fetching…" or "Change Image",
            glyph   = loading and "loader-2" or "refresh",
            variant = "primary",
            enabled = not loading,
            onClick = "onChangeImage",
        })
    }

    local trigger = noctalia.getConfig("immich_rotation_trigger") or "manual"
    if trigger ~= "manual" then
        local paused = isPaused()
        table.insert(actionButtons, ui.button({
            text    = paused and "Resume Auto" or "Pause Auto",
            glyph   = paused and "play" or "pause",
            variant = "outline",
            onClick = "onTogglePause",
        }))
    end

    if currentAssetId then
        local isFav = currentMetadata and currentMetadata.isFavorite
        table.insert(actionButtons, ui.button({
            text    = isFav and "Favorited" or "Favorite",
            glyph   = "heart",
            variant = isFav and "primary" or "outline",
            onClick = "onToggleFavorite",
        }))
    end

    table.insert(actionButtons, ui.button({
        text    = "Open Immich",
        glyph   = "external-link",
        variant = "outline",
        onClick = "onOpenImmich",
    }))

    table.insert(bodyRow, ui.column({ gap = 8 }, actionButtons))

    -- Right Column: Metadata
    if currentMetadata then
        local metaList = {}
        
        -- Title
        table.insert(metaList, ui.label({
            text       = "PHOTO INFO",
            fontSize   = 10,
            fontWeight = "bold",
            color      = "primary",
        }))

        -- Date
        if currentMetadata.fileCreatedAt then
            local dateStr = currentMetadata.fileCreatedAt:match("^(%d+%-%d+%-%d+)")
            if dateStr then
                table.insert(metaList, ui.row({ align = "center", gap = 8 }, {
                    ui.glyph({ name = "calendar", size = 14, color = "on_surface_variant" }),
                    ui.label({ text = dateStr, fontSize = 12, color = "on_surface" })
                }))
            end
        end

        local exif = currentMetadata.exifInfo
        if exif then
            -- Location
            local loc = {}
            if exif.city and exif.city ~= "" then table.insert(loc, exif.city) end
            if exif.country and exif.country ~= "" then table.insert(loc, exif.country) end
            if #loc > 0 then
                table.insert(metaList, ui.row({ align = "center", gap = 8 }, {
                    ui.glyph({ name = "map-pin", size = 14, color = "on_surface_variant" }),
                    ui.label({ text = table.concat(loc, ", "), fontSize = 12, color = "on_surface" })
                }))
            end

            -- Camera
            local cam = {}
            if exif.make and exif.make ~= "" then table.insert(cam, exif.make) end
            if exif.model and exif.model ~= "" then table.insert(cam, exif.model) end
            if #cam > 0 then
                table.insert(metaList, ui.row({ align = "center", gap = 8 }, {
                    ui.glyph({ name = "camera", size = 14, color = "on_surface_variant" }),
                    ui.label({ text = table.concat(cam, " "), fontSize = 12, color = "on_surface" })
                }))
            end
        end

        if #metaList > 1 then
            table.insert(bodyRow, ui.column({ gap = 6 }, metaList))
        end
    end

    table.insert(children, ui.row({ gap = 24, align = "start" }, bodyRow))

    panel.render(ui.column({ gap = 12, padding = 16 }, children))
end

-- ── Entry points ──────────────────────────────────────────────────────────────

function onOpen(context)
    loading = false

    if not currentMetadata then
        local metaStr = noctalia.readFile(CACHE_DIR .. "/metadata.json")
        if metaStr and metaStr ~= "" then
            local ok, parsed = pcall(noctalia.json.decode, metaStr)
            if ok and parsed then 
                currentMetadata = parsed 
                currentAssetId = parsed.id
            end
        end
    end

    render()
end

function onClose()
    loading = false
end

-- ── Button callbacks ──────────────────────────────────────────────────────────

function onCloseClicked()
    panel.close()
end

function onTogglePause()
    setPaused(not isPaused())
    render()
end

function onToggleFavorite()
    if not currentAssetId then return end
    
    local url, apiKey = resolveConfig()
    if url == "" or apiKey == "" then return end

    local isFav = currentMetadata and currentMetadata.isFavorite
    local newState = not isFav

    -- Optimistic update
    if currentMetadata then currentMetadata.isFavorite = newState end
    render()

    noctalia.http({
        url     = url .. "/assets/" .. currentAssetId,
        method  = "PUT",
        body    = noctalia.json.encode({ isFavorite = newState }),
        headers = {
            "Accept: application/json",
            "Content-Type: application/json",
            "x-api-key: " .. apiKey,
        },
    }, function(resp)
        if not resp.ok then
            -- Revert
            if currentMetadata then currentMetadata.isFavorite = not newState end
            noctalia.notifyError("Immich Wallpaper", "Failed to favorite image")
            render()
        else
            -- update cache
            local metaJson = noctalia.json.encode(currentMetadata)
            if metaJson then
                noctalia.writeFile(CACHE_DIR .. "/metadata.json", metaJson)
            end
        end
    end)
end

function onChangeImage()
    if loading then return end

    local url, apiKey = resolveConfig()

    if url == "" or apiKey == "" then
        noctalia.notifyError(
            "Immich Wallpaper",
            "URL or API key is not configured.\n" ..
            "Set them in Settings → Plugins, or in ~/.config/immich-wallpaper/config"
        )
        return
    end

    setLoading(true)
    render()

    -- Step 1: pick a random asset ─────────────────────────────────────────────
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
            noctalia.notifyError("Immich Wallpaper", "Search failed: HTTP " .. tostring(resp.status))
            setLoading(false); render(); return
        end

        local data, decodeErr = noctalia.json.decode(resp.body)
        if not data or type(data) ~= "table" or #data == 0 then
            noctalia.notifyError("Immich Wallpaper",
                "No images returned" .. (decodeErr and (": " .. decodeErr) or ""))
            setLoading(false); render(); return
        end

        local assetId = data[1].id
        if not assetId then
            noctalia.notifyError("Immich Wallpaper", "Invalid asset data from Immich")
            setLoading(false); render(); return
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

            currentAssetId = assetId
            currentMetadata = fullData

            -- Save metadata to cache safely
            local metaJson = noctalia.json.encode(fullData)
            if metaJson then
                local escapedJson = metaJson:gsub("'", "'\\''")
                noctalia.runAsync("echo '" .. escapedJson .. "' > " .. CACHE_DIR .. "/metadata.json")
            end

            -- Step 2: download the original image ─────────────────────────────────
            -- Use ?apiKey= query param since noctalia.download doesn't support headers
            local downloadUrl = url .. "/assets/" .. assetId
                             .. "/original?apiKey=" .. noctalia.string.urlEncode(apiKey)

            -- Create the directory just in case
            noctalia.runAsync("mkdir -p " .. CACHE_DIR)
            
            -- Use a unique filename so Noctalia detects a path change and forces a reload
            local uniquePath = CACHE_DIR .. "/wallpaper_" .. assetId .. ".jpg"

            noctalia.download(downloadUrl, uniquePath, function(ok)
                if ok then
                    -- Read the mode from the plugin config
                    local mode = noctalia.getConfig("immich_wallpaper_mode")
                    if not mode or mode == "" then mode = "crop" end

                    -- Ensure the global setting matches our plugin preference
                    setWallpaperMode(mode)
                    
                    -- Wait a tiny bit for bash to finish writing the file, then set wallpaper
                    noctalia.runAsync(string.format([[bash -c '
                        LOG="/tmp/immich-wallpaper.log"
                        echo "[$(date)] panel.luau fetched new image %s, setting mode %s" >> "$LOG"
                        noctalia msg config-reload
                        sleep 0.2
                        noctalia msg wallpaper-set %s
                        echo "%d" > %s/last_change_time
                    ']], uniquePath, mode, uniquePath, os.time(), CACHE_DIR))
                    
                    -- Cleanup old wallpapers to save space
                    noctalia.runAsync("find " .. CACHE_DIR .. " -name 'wallpaper_*.jpg' ! -name 'wallpaper_" .. assetId .. ".jpg' -delete")
                else
                    noctalia.notifyError("Immich Wallpaper", "Image download failed")
                end

                setLoading(false); render()
            end)
        end)
    end)
end

function onOpenImmich()
    local url, _ = resolveConfig()
    if url == "" then 
        url = "https://demo.immich.app"
    else
        -- Strip /api suffix so we open the web UI, not the API root
        url = url:gsub("/api$", ""):gsub("/$", "")
    end

    if currentAssetId then
        noctalia.runAsync("xdg-open " .. url .. "/photos/" .. currentAssetId)
    else
        -- Fallback: Use shell to find the cached wallpaper since io.popen might be sandboxed
        local cmd = string.format(
            "bash -c 'f=$(ls %s/wallpaper_*.jpg 2>/dev/null | head -n 1); if [ -n \"$f\" ]; then id=$(basename \"$f\" | sed -E \"s/wallpaper_(.*)\\.jpg/\\1/\"); xdg-open \"%s/photos/$id\"; else xdg-open \"%s\"; fi'",
            CACHE_DIR, url, url
        )
        noctalia.runAsync(cmd)
    end
end

-- ── Wallpaper Mode callbacks ──────────────────────────────────────────────────

function setWallpaperMode(mode)
    local configPath = noctalia.expandPath("~/.config/noctalia/settings.toml")
    local content = noctalia.readFile(configPath)
    if not content then content = "" end

    local globalMode = content:match("\n?fill_mode%s*=%s*\"([^\"]+)\"")
    if globalMode ~= mode then
        local hasWallpaperSection = content:match("%[wallpaper%]")
        if hasWallpaperSection then
            if globalMode then
                content = content:gsub("(\n?fill_mode%s*=[^\n]*)", "\nfill_mode = \"" .. mode .. "\"")
            else
                content = content:gsub("(%[wallpaper%])", "%1\nfill_mode = \"" .. mode .. "\"")
            end
        else
            content = content .. "\n\n[wallpaper]\nfill_mode = \"" .. mode .. "\"\n"
        end
        noctalia.writeFile(configPath, content)
    end
end
