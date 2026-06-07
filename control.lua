local SHORTCUT_NAME = "factory-footprints-toggle"
local REFRESH_TICKS = 30

local SUPPORTED_ENTITY_TYPES = {
    ["assembling-machine"] = true,
    furnace = true,
    lab = true,
    ["mining-drill"] = true,
    reactor = true,
    ["rocket-silo"] = true
}

local function init_storage()
    storage.enabled_players = storage.enabled_players or {}
    storage.player_render_objects = storage.player_render_objects or {}
end

local function destroy_player_overlays(player_index)
    local objects = storage.player_render_objects[player_index]
    if not objects then
        return
    end

    for _, object in pairs(objects) do
        if object.valid then
            object.destroy()
        end
    end

    storage.player_render_objects[player_index] = {}
end

local function set_shortcut_state(player)
    player.set_shortcut_toggled(SHORTCUT_NAME, storage.enabled_players[player.index] == true)
end

local function box_size(box)
    return math.max(box.right_bottom.x - box.left_top.x, box.right_bottom.y - box.left_top.y)
end

local function should_draw(entity, min_size)
    return entity.valid
        and SUPPORTED_ENTITY_TYPES[entity.type] == true
        and box_size(entity.bounding_box) >= min_size
end

local function draw_footprint(player, entity)
    local box = entity.bounding_box

    return rendering.draw_rectangle{
        surface = entity.surface,
        left_top = box.left_top,
        right_bottom = box.right_bottom,
        color = {r = 1, g = 0.12, b = 0.1, a = 0.95},
        width = 4,
        filled = false,
        players = {player},
        draw_on_ground = false,
        time_to_live = REFRESH_TICKS + 5
    }
end

local function refresh_player_overlays(player_index)
    init_storage()

    if not storage.enabled_players[player_index] then
        destroy_player_overlays(player_index)
        return
    end

    local player = game.get_player(player_index)
    if not player or not player.connected then
        destroy_player_overlays(player_index)
        return
    end

    destroy_player_overlays(player_index)

    local radius = settings.get_player_settings(player)["factory-footprints-radius"].value
    local min_size = settings.get_player_settings(player)["factory-footprints-min-size"].value
    local entities = player.surface.find_entities_filtered{
        position = player.position,
        radius = radius
    }

    local objects = {}

    for _, entity in pairs(entities) do
        if should_draw(entity, min_size) then
            table.insert(objects, draw_footprint(player, entity))
        end
    end

    storage.player_render_objects[player_index] = objects
end

script.on_init(function()
    init_storage()
end)

script.on_configuration_changed(function()
    init_storage()

    for _, player in pairs(game.players) do
        set_shortcut_state(player)
        refresh_player_overlays(player.index)
    end
end)

script.on_event(defines.events.on_player_created, function(event)
    init_storage()

    local player = game.get_player(event.player_index)
    if player then
        set_shortcut_state(player)
    end
end)

script.on_event(defines.events.on_lua_shortcut, function(event)
    if event.prototype_name ~= SHORTCUT_NAME then
        return
    end

    init_storage()

    local player = game.get_player(event.player_index)
    if not player then
        return
    end

    storage.enabled_players[event.player_index] = not storage.enabled_players[event.player_index]
    set_shortcut_state(player)
    refresh_player_overlays(event.player_index)
end)

script.on_event(defines.events.on_player_changed_position, function(event)
    refresh_player_overlays(event.player_index)
end)

script.on_nth_tick(REFRESH_TICKS, function()
    init_storage()

    for player_index in pairs(storage.enabled_players) do
        refresh_player_overlays(player_index)
    end
end)

script.on_event(defines.events.on_runtime_mod_setting_changed, function(event)
    if event.setting ~= "factory-footprints-radius" and event.setting ~= "factory-footprints-min-size" then
        return
    end

    if event.player_index then
        refresh_player_overlays(event.player_index)
    end
end)
