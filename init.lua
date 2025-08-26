
-- display_radar — Radar HUD avec fond PNG et points rouges pour NPC
-- Luanti/Minetest 5.13.0+ — Licence : MIT

-- === Réglages globaux (minetest.conf / world.mt) ===
local function get_number(name, default)
    local s = minetest.settings:get(name)
    local n = tonumber(s or "")
    return n or default
end
local function get_string(name, default)
    local s = minetest.settings:get(name)
    if s == nil or s == "" then return default end
    return s
end
local function get_bool(name, default)
    local s = minetest.settings:get_bool(name)
    if s == nil then return default end
    return s
end

local CFG = {
    default_texture     = get_string("display_radar.default_texture", "npc_radar_bg.png"),
    default_anchor      = get_string("display_radar.default_anchor", "left"),
    default_size_px     = get_number("display_radar.default_size_px", 128),
    default_src_px      = get_number("display_radar.default_src_px", 128),
    default_posx        = tonumber(get_string("display_radar.default_posx", "0.5")) or 0.5,
    default_posy        = tonumber(get_string("display_radar.default_posy", "0.5")) or 0.5,
    default_margin_px   = get_number("display_radar.default_margin_px", 0),

    -- Ciblage des entités à afficher sur le radar
    entity_names        = get_string("display_radar.entity_names", "npc_wander:npc"), -- liste CSV, ex: "npc_wander:npc,my_mobs:soldier"
    match_mode          = get_string("display_radar.match_mode", "exact"),  -- exact | substring
    -- rétro-compat : si entity_name_filter est défini, on l'utilise en mode substring
    legacy_filter       = get_string("display_radar.entity_name_filter", ""),

    scan_radius         = get_number("display_radar.scan_radius", 64),
    update_interval     = get_number("display_radar.update_interval", 0.25),
    dot_size_px         = get_number("display_radar.dot_size_px", 6),
    dot_src_px          = get_number("display_radar.dot_src_px", 8),
    rotate_with_yaw     = get_bool("display_radar.rotate_with_yaw", true),
}

-- Transforme CSV en tableau nettoyé
local function parse_csv_list(s)
    local t = {}
    for part in string.gmatch(s or "", "([^,%s]+)") do
        table.insert(t, part)
    end
    return t
end

local ENTITY_LIST = parse_csv_list(CFG.entity_names)

local function is_tracked_entity(ent_name)
    if not ent_name or ent_name == "" then return false end
    -- Mode liste de noms (prioritaire)
    if #ENTITY_LIST > 0 then
        if CFG.match_mode == "exact" then
            for _, n in ipairs(ENTITY_LIST) do
                if ent_name == n then return true end
            end
            return false
        else -- substring
            for _, n in ipairs(ENTITY_LIST) do
                if string.find(ent_name, n, 1, true) then return true end
            end
            return false
        end
    end
    -- Rétro-compat : filtre substring simple
    if CFG.legacy_filter ~= "" then
        return string.find(ent_name, CFG.legacy_filter, 1, true) ~= nil
    end
    return false
end

-- === État par joueur ===
local player_state = {}

-- === Utilitaires HUD ===
local function compute_anchor(position, size_px, anchor, margin_px)
    local pos = { x = position.x, y = position.y }
    local off = { x = 0, y = 0 }
    local half = math.floor(size_px / 2 + 0.5)
    local m = margin_px or 0

    if anchor == "left" then
        pos.x = 0; off.x = half + m
    elseif anchor == "right" then
        pos.x = 1; off.x = -(half + m)
    elseif anchor == "top" then
        pos.y = 0; off.y = half + m
    elseif anchor == "bottom" then
        pos.y = 1; off.y = -(half + m)
    elseif anchor == "top-left" or anchor == "topleft" then
        pos.x = 0; pos.y = 0; off.x = half + m; off.y = half + m
    elseif anchor == "top-right" or anchor == "topright" then
        pos.x = 1; pos.y = 0; off.x = -(half + m); off.y = half + m
    elseif anchor == "bottom-left" or anchor == "bottomleft" then
        pos.x = 0; pos.y = 1; off.x = half + m; off.y = -(half + m)
    elseif anchor == "bottom-right" or anchor == "bottomright" then
        pos.x = 1; pos.y = 1; off.x = -(half + m); off.y = -(half + m)
    else
        -- center (par défaut) : ne rien changer
    end
    return pos, off
end

local function show_background(player, texture, size_px, posx, posy, src_px, anchor, margin_px)
    local name = player:get_player_name()
    local st = player_state[name] or { markers = {} }
    if st.bg_id then
        player:hud_remove(st.bg_id)
        st.bg_id = nil
    end
    src_px = src_px or CFG.default_src_px
    local scale_ratio = (size_px / src_px)
    local pos, off = compute_anchor({x = posx, y = posy}, size_px, anchor or CFG.default_anchor, margin_px or CFG.default_margin_px)

    local id = player:hud_add({
        type       = "image",
        position   = pos,
        offset     = off,
        alignment  = { x = 0, y = 0 },
        scale      = { x = scale_ratio, y = scale_ratio },
        text       = texture,
        z_index    = 100,
    })
    st.bg_id   = id
    st.bg_pos  = pos
    st.bg_off  = off
    st.size_px = size_px
    st.src_px  = src_px
    st.active  = true
    player_state[name] = st
end

local function clear_markers(player, st)
    st = st or player_state[player:get_player_name()]
    if not st or not st.markers then return end
    for _, id in ipairs(st.markers) do
        player:hud_remove(id)
    end
    st.markers = {}
end

local function ensure_marker(player, st, idx, offset_px, dot_scale_ratio, texture)
    local id = st.markers[idx]
    if not id then
        id = player:hud_add({
            type       = "image",
            position   = st.bg_pos,
            offset     = offset_px,
            alignment  = { x = 0, y = 0 },
            scale      = { x = dot_scale_ratio, y = dot_scale_ratio },
            text       = texture,
            z_index    = 110,
        })
        st.markers[idx] = id
    else
        player:hud_change(id, "offset", offset_px)
        player:hud_change(id, "scale", { x = dot_scale_ratio, y = dot_scale_ratio })
        player:hud_change(id, "text", texture)
    end
end

local function remove_extra_markers(player, st, used_count)
    for i = used_count + 1, #st.markers do
        local id = st.markers[i]
        if id then player:hud_remove(id) end
        st.markers[i] = nil
    end
end

-- === Commande ===
minetest.register_chatcommand("display_radar", {
    params = "[off | <texture.png> [size_px] [posx posy] [src_px] [anchor] [margin_px]]",
    description = "Affiche/masque un radar HUD et marque en rouge les entités ciblées (rayon "..tostring(CFG.scan_radius).." nodes).",
    func = function(name, param)
        local player = minetest.get_player_by_name(name)
        if not player then return false, "Joueur introuvable." end

        local args = {}
        for w in string.gmatch(param or "", "%S+") do table.insert(args, w) end

        if args[1] == "off" then
            local st = player_state[name]
            if st and st.bg_id then player:hud_remove(st.bg_id); st.bg_id = nil end
            if st then clear_markers(player, st); st.active = false end
            return true, "Radar masqué."
        end

        local texture = args[1] or CFG.default_texture
        local size_px = tonumber(args[2]) or CFG.default_size_px
        local posx    = tonumber(args[3]) or CFG.default_posx
        local posy    = tonumber(args[4]) or CFG.default_posy

        local anchor  = CFG.default_anchor
        local src_px  = CFG.default_src_px
        local margin  = CFG.default_margin_px

        if args[5] then
            local n = tonumber(args[5])
            if n then
                src_px = n
                anchor = args[6] or CFG.default_anchor
                margin = tonumber(args[7]) or CFG.default_margin_px
            else
                anchor = args[5]
                margin = tonumber(args[6]) or CFG.default_margin_px
                src_px = tonumber(args[7]) or CFG.default_src_px
            end
        end

        show_background(player, texture, size_px, posx, posy, src_px, anchor, margin)
        return true, string.format("Radar '%s' affiché (%d px), ancre=%s. Cibles: %s (%s)",
            texture, size_px, anchor, CFG.entity_names, CFG.match_mode)
    end
})

-- === Mise à jour périodique des points rouges ===
local acc = 0
minetest.register_globalstep(function(dtime)
    acc = acc + dtime
    if acc < CFG.update_interval then return end
    acc = 0

    local R = CFG.scan_radius

    for _, player in ipairs(minetest.get_connected_players()) do
        local name = player:get_player_name()
        local st = player_state[name]
        if st and st.active and st.bg_id then
            local ppos = player:get_pos()
            local objects = minetest.get_objects_inside_radius(ppos, R)

            local used = 0
            local px_per_node = (st.size_px / 2) / R
            local dot_ratio = CFG.dot_size_px / CFG.dot_src_px
            local yaw = player:get_look_horizontal() or 0

            for _, obj in ipairs(objects) do
                if not obj:is_player() then
                    local ent = obj:get_luaentity()
                    if ent and ent.name and is_tracked_entity(ent.name) then
                        local opos = obj:get_pos()
                        if opos then
                            local dx = opos.x - ppos.x
                            local dz = opos.z - ppos.z

                            if CFG.rotate_with_yaw and yaw ~= 0 then
                                local c, s = math.cos(-yaw), math.sin(-yaw)
                                local rx = c*dx - s*dz
                                local rz = s*dx + c*dz
                                dx, dz = rx, rz
                            end

                            if dx*dx + dz*dz <= R*R + 0.0001 then
                                local offx = math.floor(dx * px_per_node + 0.5)
                                local offy = math.floor((-dz) * px_per_node + 0.5)
                                used = used + 1
                                ensure_marker(player, st, used, { x = st.bg_off.x + offx, y = st.bg_off.y + offy }, dot_ratio, "display_radar_dot_red.png")
                            end
                        end
                    end
                end
            end

            remove_extra_markers(player, st, used)
        end
    end
end)

minetest.register_on_leaveplayer(function(player)
    if not player then return end
    local name = player:get_player_name()
    local st = player_state[name]
    if not st then return end
    if st.bg_id then player:hud_remove(st.bg_id); st.bg_id = nil end
    clear_markers(player, st)
    st.active = false
end)
