-- panel.luau – Noctalia v5 popup panel for Immich Wallpaper Rotator
-- Opened/closed by the bar widget. Contains "Change Image" and "Open Immich" actions.

local immichUrl = ""
local loading   = false

-- ── Helpers ──────────────────────────────────────────────────────────────────

local function notifyBar(isLoading)
    -- Shared state channel: bar widget watches "loading" via noctalia.state.watch
    if noctalia.state and noctalia.state.set then
        noctalia.state.set("loading", isLoading)
    end
end

local function render()
    panel.render(
        ui.column({ gap = 12, padding = 16 }, {

            -- Header row ─────────────────────────────────────────────────────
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

            -- Action buttons ─────────────────────────────────────────────────
            ui.column({ gap = 8 }, {

                -- Change Image
                ui.button({
                    text    = loading and "Fetching…" or "Change Image",
                    glyph   = loading and "loader-2" or "refresh",
                    variant = "primary",
                    enabled = not loading,
                    onClick = "onChangeImage",
                }),

                -- Open Immich in browser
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

-- ── Entry point ───────────────────────────────────────────────────────────────

function onOpen(context)
    immichUrl = noctalia.getConfig("immich_url") or ""
    loading   = false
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
    loading = true
    notifyBar(true)
    render()

    -- noctalia.runAsync(cmd, cb) runs a shell command and delivers the result
    noctalia.runAsync("immich-wallpaper", function(result)
        loading = false
        notifyBar(false)
        render()
        if result.exitCode ~= 0 then
            noctalia.notify("Immich Wallpaper", "Script failed (exit " .. tostring(result.exitCode) .. ")")
        end
    end)
end

function onOpenImmich()
    local url = immichUrl ~= "" and immichUrl or "https://demo.immich.app"
    noctalia.runAsync("xdg-open " .. url)
end
