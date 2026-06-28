-- panel.luau – Noctalia v5 popup panel for Immich Wallpaper Rotator
-- Implements full Immich API integration natively – no external script needed.

local loading = false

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
    panel.render(
        ui.column({ gap = 12, padding = 16 }, {

            -- Header ──────────────────────────────────────────────────────────
            ui.row({ align = "center", justify = "space_between" }, {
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
            }),

            ui.separator({}),

            -- Actions ─────────────────────────────────────────────────────────
            ui.column({ gap = 8 }, {
                ui.button({
                    text    = loading and "Fetching…" or "Change Image",
                    glyph   = loading and "loader-2" or "refresh",
                    variant = "primary",
                    enabled = not loading,
                    onClick = "onChangeImage",
                }),
                ui.button({
                    text    = "Open Immich",
                    glyph   = "external-link",
                    variant = "outline",
                    onClick = "onOpenImmich",
                }),
            }),
        })
    )
end

-- ── Entry points ──────────────────────────────────────────────────────────────

function onOpen(context)
    loading = false
    render()
end

function onClose()
    loading = false
end

-- ── Button callbacks ──────────────────────────────────────────────────────────

function onCloseClicked()
    panel.close()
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
                -- Step 3: tell Noctalia to reload
                if noctalia.setWallpaper then
                    noctalia.setWallpaper(uniquePath)
                else
                    noctalia.runAsync("noctalia msg wallpaper-set " .. uniquePath)
                end
                
                -- Cleanup old wallpapers to save space
                noctalia.runAsync("find " .. CACHE_DIR .. " -name 'wallpaper_*.jpg' ! -name 'wallpaper_" .. assetId .. ".jpg' -delete")
            else
                noctalia.notifyError("Immich Wallpaper", "Image download failed")
            end

            setLoading(false); render()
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
    noctalia.runAsync("xdg-open " .. url)
end
