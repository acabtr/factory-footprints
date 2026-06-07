local SHORTCUT_NAME = "factory-footprints-toggle"
local TOGGLE_INPUT_NAME = "factory-footprints-toggle-input"
local REFRESH_TICKS = 30

local FOOTPRINT_ENTITY_TYPES = {
    ["assembling-machine"] = true,
    furnace = true,
    lab = true,
    ["mining-drill"] = true,
    reactor = true,
    ["rocket-silo"] = true
}

local ICON_ENTITY_TYPES = {
    ["electric-pole"] = true,
    inserter = true,
    loader = true,
    ["loader-1x1"] = true,
    ["linked-belt"] = true,
    pipe = true,
    ["pipe-to-ground"] = true,
    splitter = true,
    ["transport-belt"] = true,
    ["underground-belt"] = true
}

local BELT_ENTITY_TYPES = {
    loader = true,
    ["loader-1x1"] = true,
    ["linked-belt"] = true,
    splitter = true,
    ["transport-belt"] = true,
    ["underground-belt"] = true
}

local PIPE_ENTITY_TYPES = {
    pipe = true,
    ["pipe-to-ground"] = true
}

local BASE_RENDERING = {
    draw_on_ground = false,
    time_to_live = REFRESH_TICKS + 5
}

local PIPE_VISUALIZER_DEFAULT_COLOR = {r = 0.4, g = 0.4, b = 0.4, a = 0.72}
local refresh_player_overlays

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
    player.set_shortcut_available(SHORTCUT_NAME, true)
    player.set_shortcut_toggled(SHORTCUT_NAME, storage.enabled_players[player.index] == true)
end

local function toggle_player_overlays(player_index)
    init_storage()

    local player = game.get_player(player_index)
    if not player then
        return
    end

    storage.enabled_players[player_index] = not storage.enabled_players[player_index]
    set_shortcut_state(player)
    refresh_player_overlays(player_index)
end

local function box_size(box)
    return math.max(box.right_bottom.x - box.left_top.x, box.right_bottom.y - box.left_top.y)
end

local function entity_footprint_type(entity)
    if entity.type == "entity-ghost" then
        return entity.ghost_type
    end

    return entity.type
end

local function entity_center(entity)
    local position = entity.position

    return {x = position.x, y = position.y}
end

local function direction_vector(entity)
    local direction = entity.direction

    if direction == defines.direction.north then
        return {x = 0, y = -1}
    elseif direction == defines.direction.east then
        return {x = 1, y = 0}
    elseif direction == defines.direction.south then
        return {x = 0, y = 1}
    elseif direction == defines.direction.west then
        return {x = -1, y = 0}
    end

    return {x = 0, y = -1}
end

local function add_position(position, vector, scale)
    return {
        x = position.x + vector.x * scale,
        y = position.y + vector.y * scale
    }
end

local function perpendicular(vector)
    return {x = -vector.y, y = vector.x}
end

local function normalize(vector)
    local length = math.sqrt(vector.x * vector.x + vector.y * vector.y)

    if length == 0 then
        return {x = 0, y = -1}
    end

    return {x = vector.x / length, y = vector.y / length}
end

local function push(objects, object)
    table.insert(objects, object)
end

local function render_options(player, entity)
    return {
        surface = entity.surface,
        players = {player},
        draw_on_ground = BASE_RENDERING.draw_on_ground,
        time_to_live = BASE_RENDERING.time_to_live
    }
end

local function draw_arrowhead(objects, player, entity, tip, direction, size, color)
    local unit = normalize(direction)
    local side = perpendicular(unit)
    local base = add_position(tip, unit, -size)
    local half_width = size * 0.42
    local options = render_options(player, entity)

    push(objects, rendering.draw_polygon{
        surface = options.surface,
        vertices = {
            tip,
            add_position(base, side, half_width),
            add_position(base, side, -half_width)
        },
        color = color,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
end

local function draw_corner_brackets(objects, player, entity, center, radius, color)
    local length = radius * 0.45
    local options = render_options(player, entity)
    local corners = {
        {x = -1, y = -1},
        {x = 1, y = -1},
        {x = -1, y = 1},
        {x = 1, y = 1}
    }

    for _, corner in pairs(corners) do
        local x = center.x + corner.x * radius
        local y = center.y + corner.y * radius
        local x_inner = x - corner.x * length
        local y_inner = y - corner.y * length

        push(objects, rendering.draw_line{
            surface = options.surface,
            from = {x = x, y = y},
            to = {x = x_inner, y = y},
            color = color,
            width = 2,
            players = options.players,
            draw_on_ground = options.draw_on_ground,
            time_to_live = options.time_to_live
        })
        push(objects, rendering.draw_line{
            surface = options.surface,
            from = {x = x, y = y},
            to = {x = x, y = y_inner},
            color = color,
            width = 2,
            players = options.players,
            draw_on_ground = options.draw_on_ground,
            time_to_live = options.time_to_live
        })
    end
end

local function draw_footprint(objects, player, entity)
    local box = entity.bounding_box
    local options = render_options(player, entity)

    push(objects, rendering.draw_rectangle{
        surface = options.surface,
        left_top = box.left_top,
        right_bottom = box.right_bottom,
        color = {r = 1, g = 0.12, b = 0.1, a = 0.72},
        width = 3,
        filled = false,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
end

local function draw_belt_icon(objects, player, entity)
    local center = entity_center(entity)
    local forward = direction_vector(entity)
    local side = perpendicular(forward)
    local options = render_options(player, entity)
    local color = {r = 1, g = 0.86, b = 0.04, a = 0.7}

    push(objects, rendering.draw_line{
        surface = options.surface,
        from = add_position(center, forward, -0.34),
        to = add_position(center, forward, 0.3),
        color = color,
        width = 3,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
    push(objects, rendering.draw_line{
        surface = options.surface,
        from = add_position(add_position(center, side, -0.25), forward, -0.22),
        to = add_position(add_position(center, side, 0.25), forward, -0.22),
        color = {r = 0.35, g = 0.25, b = 0.16, a = 0.55},
        width = 2,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
    draw_arrowhead(objects, player, entity, add_position(center, forward, 0.43), forward, 0.34, color)
end

local function pipe_visualizer_color(entity)
    if entity.type == "entity-ghost" or not entity.fluidbox then
        return PIPE_VISUALIZER_DEFAULT_COLOR
    end

    for i = 1, #entity.fluidbox do
        local fluid = entity.fluidbox[i]
        if fluid and fluid.name and prototypes.fluid[fluid.name] then
            local color = prototypes.fluid[fluid.name].base_color
            return {r = color.r, g = color.g, b = color.b, a = 0.72}
        end
    end

    return PIPE_VISUALIZER_DEFAULT_COLOR
end

local function draw_pipe_segment(objects, options, center, direction, color)
    push(objects, rendering.draw_line{
        surface = options.surface,
        from = center,
        to = add_position(center, direction, 0.48),
        color = {r = color.r, g = color.g, b = color.b, a = 0.22},
        width = 7,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
    push(objects, rendering.draw_line{
        surface = options.surface,
        from = center,
        to = add_position(center, direction, 0.48),
        color = color,
        width = 3,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
end

local function pipe_connection_directions(entity)
    if entity_footprint_type(entity) == "pipe-to-ground" then
        return {direction_vector(entity)}
    end

    return {
        {x = 0, y = -1},
        {x = 1, y = 0},
        {x = 0, y = 1},
        {x = -1, y = 0}
    }
end

local function draw_pipe_icon(objects, player, entity)
    local center = entity_center(entity)
    local options = render_options(player, entity)
    local color = pipe_visualizer_color(entity)

    for _, direction in pairs(pipe_connection_directions(entity)) do
        draw_pipe_segment(objects, options, center, direction, color)
    end

    push(objects, rendering.draw_circle{
        surface = options.surface,
        target = center,
        color = {r = color.r, g = color.g, b = color.b, a = 0.24},
        radius = 0.24,
        filled = true,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
    push(objects, rendering.draw_circle{
        surface = options.surface,
        target = center,
        color = color,
        radius = 0.19,
        width = 2,
        filled = false,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
end

local function draw_power_pole_icon(objects, player, entity)
    local center = entity_center(entity)
    local options = render_options(player, entity)
    local color = {r = 1, g = 0.62, b = 0.02, a = 0.68}

    push(objects, rendering.draw_line{
        surface = options.surface,
        from = {x = center.x, y = center.y + 0.42},
        to = {x = center.x, y = center.y - 0.42},
        color = color,
        width = 3,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
    push(objects, rendering.draw_line{
        surface = options.surface,
        from = {x = center.x - 0.34, y = center.y - 0.18},
        to = {x = center.x + 0.34, y = center.y - 0.18},
        color = color,
        width = 2,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
    push(objects, rendering.draw_circle{
        surface = options.surface,
        target = {x = center.x, y = center.y - 0.18},
        color = {r = 1, g = 0.95, b = 0.72, a = 0.65},
        radius = 0.1,
        width = 1,
        filled = false,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
end

local function inserter_pickup_position(entity)
    if entity.type ~= "entity-ghost" and entity.pickup_position then
        return entity.pickup_position
    end

    return add_position(entity_center(entity), direction_vector(entity), -1.2)
end

local function inserter_drop_position(entity)
    if entity.type ~= "entity-ghost" and entity.drop_position then
        return entity.drop_position
    end

    return add_position(entity_center(entity), direction_vector(entity), 1.2)
end

local function draw_inserter_icon(objects, player, entity)
    local pickup = inserter_pickup_position(entity)
    local drop = inserter_drop_position(entity)
    local vector = normalize({x = drop.x - pickup.x, y = drop.y - pickup.y})
    local options = render_options(player, entity)
    local color = {r = 1, g = 0.88, b = 0.02, a = 0.72}

    push(objects, rendering.draw_line{
        surface = options.surface,
        from = pickup,
        to = drop,
        color = color,
        width = 3,
        gap_length = 0.16,
        dash_length = 0.24,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })

    draw_arrowhead(objects, player, entity, add_position(pickup, vector, 0.65), vector, 0.32, color)
    draw_arrowhead(objects, player, entity, add_position(drop, vector, -0.32), vector, 0.32, color)
    draw_corner_brackets(objects, player, entity, pickup, 0.34, {r = 1, g = 1, b = 1, a = 0.65})
    draw_corner_brackets(objects, player, entity, drop, 0.34, {r = 0.08, g = 0.95, b = 0.12, a = 0.68})
end

local function draw_icon(objects, player, entity)
    local entity_type = entity_footprint_type(entity)

    if BELT_ENTITY_TYPES[entity_type] then
        draw_belt_icon(objects, player, entity)
    elseif PIPE_ENTITY_TYPES[entity_type] then
        draw_pipe_icon(objects, player, entity)
    elseif entity_type == "electric-pole" then
        draw_power_pole_icon(objects, player, entity)
    elseif entity_type == "inserter" then
        draw_inserter_icon(objects, player, entity)
    end
end

local function draw_entity_overlays(objects, player, entity, min_size)
    local entity_type = entity_footprint_type(entity)

    if FOOTPRINT_ENTITY_TYPES[entity_type] and box_size(entity.bounding_box) >= min_size then
        draw_footprint(objects, player, entity)
    end

    if ICON_ENTITY_TYPES[entity_type] then
        draw_icon(objects, player, entity)
    end
end

refresh_player_overlays = function(player_index)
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
        if entity.valid then
            draw_entity_overlays(objects, player, entity, min_size)
        end
    end

    storage.player_render_objects[player_index] = objects
end

remote.add_interface("factory-footprints", {
    set_player_enabled = function(player_index, enabled)
        init_storage()

        local player = game.get_player(player_index)
        if not player then
            return false
        end

        storage.enabled_players[player_index] = enabled == true
        set_shortcut_state(player)
        refresh_player_overlays(player_index)

        return true
    end,
    refresh_player = function(player_index)
        refresh_player_overlays(player_index)
    end
})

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

script.on_event(defines.events.on_player_joined_game, function(event)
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

    toggle_player_overlays(event.player_index)
end)

script.on_event(TOGGLE_INPUT_NAME, function(event)
    toggle_player_overlays(event.player_index)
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
