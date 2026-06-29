local SHORTCUT_NAME = "factory-footprints-toggle"
local TOGGLE_INPUT_NAME = "factory-footprints-toggle-input"
local REFRESH_TICKS = 30
local TILE_SIZE_PIXELS = 32
local VIEWPORT_MARGIN = 2
local OCCLUSION_JOIN_GAP = 1.5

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

local SUPPORTED_ENTITY_TYPES = {
    "assembling-machine",
    "electric-pole",
    "entity-ghost",
    "furnace",
    "inserter",
    "lab",
    "loader",
    "loader-1x1",
    "linked-belt",
    "mining-drill",
    "pipe",
    "pipe-to-ground",
    "reactor",
    "rocket-silo",
    "splitter",
    "transport-belt",
    "underground-belt"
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

local BELT_VISUALIZER_COLOR = {r = 1, g = 1, b = 0, a = 0.58}
local BELT_VISUALIZER_LANE_OFFSET = 15 / 64
local BELT_VISUALIZER_WIDTH = 1
local BELT_VISUALIZER_ARC_HALF_WIDTH = BELT_VISUALIZER_WIDTH / 64
local UNDERGROUND_DASH_LENGTH = 3 / 16
local UNDERGROUND_GAP_LENGTH = 0.5 - UNDERGROUND_DASH_LENGTH
local PIPE_VISUALIZER_DEFAULT_COLOR = {r = 0.4, g = 0.4, b = 0.4, a = 0.72}
local GHOST_COLOR = {r = 0.18, g = 0.82, b = 1, a = 0.62}
local GHOST_DASH_LENGTH = 0.12
local GHOST_GAP_LENGTH = 0.1
local refresh_player_overlays

local BELT_CURVE_CENTER_OFFSETS = {
    [defines.direction.north] = {x = -0.5, y = -0.5},
    [defines.direction.east] = {x = 0.5, y = -0.5},
    [defines.direction.south] = {x = 0.5, y = 0.5},
    [defines.direction.west] = {x = -0.5, y = 0.5}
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

local function player_can_see_entity_sprites(player)
    return player.render_mode ~= defines.render_mode.chart
end

local function player_view_area(player)
    local resolution = player.display_resolution
    local zoom = math.max(player.zoom, 0.01)
    local half_width = resolution.width / TILE_SIZE_PIXELS / zoom / 2 + VIEWPORT_MARGIN
    local half_height = resolution.height / TILE_SIZE_PIXELS / zoom / 2 + VIEWPORT_MARGIN

    return {
        left_top = {
            x = player.position.x - half_width,
            y = player.position.y - half_height
        },
        right_bottom = {
            x = player.position.x + half_width,
            y = player.position.y + half_height
        }
    }
end

local function occlusion_area(entity)
    local box = entity.bounding_box
    local depth = math.ceil(box_size(box))

    return {
        left_top = {
            x = box.left_top.x,
            y = box.left_top.y - depth
        },
        right_bottom = {
            x = box.right_bottom.x,
            y = box.left_top.y
        }
    }
end

local function areas_are_close(first, second)
    return first.left_top.x <= second.right_bottom.x + OCCLUSION_JOIN_GAP
        and first.right_bottom.x + OCCLUSION_JOIN_GAP >= second.left_top.x
        and first.left_top.y <= second.right_bottom.y + OCCLUSION_JOIN_GAP
        and first.right_bottom.y + OCCLUSION_JOIN_GAP >= second.left_top.y
end

local function area_union(first, second)
    return {
        left_top = {
            x = math.min(first.left_top.x, second.left_top.x),
            y = math.min(first.left_top.y, second.left_top.y)
        },
        right_bottom = {
            x = math.max(first.right_bottom.x, second.right_bottom.x),
            y = math.max(first.right_bottom.y, second.right_bottom.y)
        }
    }
end

local function merge_nearby_areas(areas)
    local merged = {}

    for _, area in ipairs(areas) do
        local combined = area
        local index = 1

        while index <= #merged do
            if areas_are_close(combined, merged[index]) then
                combined = area_union(combined, merged[index])
                table.remove(merged, index)
                index = 1
            else
                index = index + 1
            end
        end

        merged[#merged + 1] = combined
    end

    return merged
end

local function entity_footprint_type(entity)
    if entity.type == "entity-ghost" then
        return entity.ghost_type
    end

    return entity.type
end

local function entity_is_ghost(entity)
    return entity.type == "entity-ghost"
end

local function ghost_color(entity, color)
    if entity_is_ghost(entity) then
        return GHOST_COLOR
    end

    return color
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

local function vector_offset(forward, side, forward_distance, side_distance)
    return {
        x = forward.x * forward_distance + side.x * side_distance,
        y = forward.y * forward_distance + side.y * side_distance
    }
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
        is_ghost = entity_is_ghost(entity),
        draw_on_ground = BASE_RENDERING.draw_on_ground,
        time_to_live = BASE_RENDERING.time_to_live
    }
end

local function entity_neighbours(entity)
    local ok, neighbours = pcall(function()
        return entity.neighbours
    end)

    if ok then
        return neighbours
    end
end

local function draw_arrowhead(objects, player, entity, tip, direction, size, color)
    local unit = normalize(direction)
    local side = perpendicular(unit)
    local base = add_position(tip, unit, -size)
    local half_width = size * 0.42
    local options = render_options(player, entity)
    local arrow_color = ghost_color(entity, color)

    push(objects, rendering.draw_polygon{
        surface = options.surface,
        vertices = {
            tip,
            add_position(base, side, half_width),
            add_position(base, side, -half_width)
        },
        color = arrow_color,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
end

local function draw_footprint(objects, player, entity)
    local box = entity.bounding_box
    local options = render_options(player, entity)
    local color = ghost_color(entity, {r = 1, g = 0.12, b = 0.1, a = 0.72})

    push(objects, rendering.draw_rectangle{
        surface = options.surface,
        left_top = box.left_top,
        right_bottom = box.right_bottom,
        color = color,
        width = options.is_ghost and 2 or 3,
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
    local color = ghost_color(entity, BELT_VISUALIZER_COLOR)
    local shape = "straight"

    if entity_footprint_type(entity) == "transport-belt" then
        local ok, belt_shape = pcall(function()
            return entity.belt_shape
        end)

        if ok and belt_shape then
            shape = belt_shape
        end
    end

    for lane = 1, 2 do
        local lane_sign = lane == 1 and -1 or 1
        local lane_center = add_position(center, side, lane_sign * BELT_VISUALIZER_LANE_OFFSET)

        if shape == "left" or shape == "right" then
            local clockwise = shape == "right"
            local curve_direction = (entity.direction + (clockwise and defines.direction.east or 0)) % 16
            local curve_center_offset = BELT_CURVE_CENTER_OFFSETS[curve_direction]
            local curve_lane = clockwise and (lane % 2 + 1) or lane
            local radius = curve_lane == 1
                and (0.5 - BELT_VISUALIZER_LANE_OFFSET)
                or (0.5 + BELT_VISUALIZER_LANE_OFFSET)

            if curve_center_offset then
                push(objects, rendering.draw_arc{
                    surface = options.surface,
                    target = add_position(center, curve_center_offset, 1),
                    color = color,
                    min_radius = radius - BELT_VISUALIZER_ARC_HALF_WIDTH,
                    max_radius = radius + BELT_VISUALIZER_ARC_HALF_WIDTH,
                    start_angle = math.rad(curve_direction * 45 / 2),
                    angle = math.rad(90),
                    players = options.players,
                    draw_on_ground = options.draw_on_ground,
                    time_to_live = options.time_to_live
                })
            end
        else
            push(objects, rendering.draw_line{
                surface = options.surface,
                from = add_position(lane_center, forward, -0.5),
                to = add_position(lane_center, forward, 0.5),
                color = color,
                width = BELT_VISUALIZER_WIDTH,
                dash_length = options.is_ghost and GHOST_DASH_LENGTH or nil,
                gap_length = options.is_ghost and GHOST_GAP_LENGTH or nil,
                players = options.players,
                draw_on_ground = options.draw_on_ground,
                time_to_live = options.time_to_live
            })
        end
    end

    if entity_footprint_type(entity) == "underground-belt" and not options.is_ghost and entity.belt_to_ground_type == "input" then
        local neighbour = entity_neighbours(entity)

        if neighbour and neighbour.valid then
            for lane = 1, 2 do
                local lane_sign = lane == 1 and -1 or 1

                push(objects, rendering.draw_line{
                    surface = options.surface,
                    from = {
                        entity = entity,
                        offset = vector_offset(forward, side, 0.5 - UNDERGROUND_DASH_LENGTH / 2, lane_sign * BELT_VISUALIZER_LANE_OFFSET)
                    },
                    to = {
                        entity = neighbour,
                        offset = vector_offset(forward, side, -(0.5 - UNDERGROUND_DASH_LENGTH / 2), lane_sign * BELT_VISUALIZER_LANE_OFFSET)
                    },
                    color = color,
                    width = BELT_VISUALIZER_WIDTH,
                    dash_length = UNDERGROUND_DASH_LENGTH,
                    gap_length = UNDERGROUND_GAP_LENGTH,
                    players = options.players,
                    draw_on_ground = options.draw_on_ground,
                    time_to_live = options.time_to_live
                })
            end
        end
    end
end

local function pipe_visualizer_color(entity)
    if entity.type == "entity-ghost" or not entity.fluidbox then
        return ghost_color(entity, PIPE_VISUALIZER_DEFAULT_COLOR)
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
        dash_length = options.is_ghost and GHOST_DASH_LENGTH or nil,
        gap_length = options.is_ghost and GHOST_GAP_LENGTH or nil,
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
        dash_length = options.is_ghost and GHOST_DASH_LENGTH or nil,
        gap_length = options.is_ghost and GHOST_GAP_LENGTH or nil,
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

local function underground_pipe_neighbours(entity)
    local neighbours = entity_neighbours(entity)

    if type(neighbours) ~= "table" then
        return {}
    end

    local center = entity_center(entity)
    local forward = direction_vector(entity)
    local side = perpendicular(forward)
    local underground_neighbours = {}
    local seen = {}

    local function check_neighbour(neighbour)
        local ok, valid = pcall(function()
            return neighbour.valid
        end)

        if not ok or not valid or entity_footprint_type(neighbour) ~= "pipe-to-ground" then
            return
        end

        local neighbour_center = entity_center(neighbour)
        local delta = {x = neighbour_center.x - center.x, y = neighbour_center.y - center.y}
        local forward_distance = delta.x * forward.x + delta.y * forward.y
        local underground_distance = math.abs(forward_distance)
        local side_distance = math.abs(delta.x * side.x + delta.y * side.y)
        local neighbour_key = neighbour.unit_number or (neighbour_center.x .. "," .. neighbour_center.y)

        if underground_distance > 0.5 and side_distance < 0.1 and not seen[neighbour_key] then
            seen[neighbour_key] = true
            underground_neighbours[#underground_neighbours + 1] = neighbour
        end
    end

    for _, fluidbox_neighbours in pairs(neighbours) do
        if type(fluidbox_neighbours) == "table" then
            for _, neighbour in pairs(fluidbox_neighbours) do
                check_neighbour(neighbour)
            end
        else
            check_neighbour(fluidbox_neighbours)
        end
    end

    return underground_neighbours
end

local function draw_underground_pipe_dash(objects, options, entity, color)
    if options.is_ghost then
        return
    end

    for _, neighbour in pairs(underground_pipe_neighbours(entity)) do
        if neighbour.valid and (not entity.unit_number or not neighbour.unit_number or entity.unit_number < neighbour.unit_number) then
            local center = entity_center(entity)
            local neighbour_center = entity_center(neighbour)
            local span_direction = normalize({
                x = neighbour_center.x - center.x,
                y = neighbour_center.y - center.y
            })
            local from_offset = vector_offset(span_direction, {x = 0, y = 0}, 0.48, 0)
            local to_offset = vector_offset(span_direction, {x = 0, y = 0}, -0.48, 0)
            local from = {entity = entity, offset = from_offset}
            local to = {entity = neighbour, offset = to_offset}

            push(objects, rendering.draw_line{
                surface = options.surface,
                from = from,
                to = to,
                color = {r = color.r, g = color.g, b = color.b, a = 0.22},
                width = 7,
                dash_length = UNDERGROUND_DASH_LENGTH,
                gap_length = UNDERGROUND_GAP_LENGTH,
                players = options.players,
                draw_on_ground = options.draw_on_ground,
                time_to_live = options.time_to_live
            })
            push(objects, rendering.draw_line{
                surface = options.surface,
                from = from,
                to = to,
                color = color,
                width = 3,
                dash_length = UNDERGROUND_DASH_LENGTH,
                gap_length = UNDERGROUND_GAP_LENGTH,
                players = options.players,
                draw_on_ground = options.draw_on_ground,
                time_to_live = options.time_to_live
            })
        end
    end
end

local function draw_pipe_icon(objects, player, entity)
    local center = entity_center(entity)
    local options = render_options(player, entity)
    local color = pipe_visualizer_color(entity)

    for _, direction in pairs(pipe_connection_directions(entity)) do
        draw_pipe_segment(objects, options, center, direction, color)
    end

    if entity_footprint_type(entity) == "pipe-to-ground" then
        draw_underground_pipe_dash(objects, options, entity, color)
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
    local color = ghost_color(entity, {r = 1, g = 0.62, b = 0.02, a = 0.68})

    push(objects, rendering.draw_line{
        surface = options.surface,
        from = {x = center.x, y = center.y + 0.42},
        to = {x = center.x, y = center.y - 0.42},
        color = color,
        width = 3,
        dash_length = options.is_ghost and GHOST_DASH_LENGTH or nil,
        gap_length = options.is_ghost and GHOST_GAP_LENGTH or nil,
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
        dash_length = options.is_ghost and GHOST_DASH_LENGTH or nil,
        gap_length = options.is_ghost and GHOST_GAP_LENGTH or nil,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })
    push(objects, rendering.draw_circle{
        surface = options.surface,
        target = {x = center.x, y = center.y - 0.18},
        color = ghost_color(entity, {r = 1, g = 0.95, b = 0.72, a = 0.65}),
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

    return add_position(entity_center(entity), direction_vector(entity), 1.2)
end

local function inserter_drop_position(entity)
    if entity.type ~= "entity-ghost" and entity.drop_position then
        return entity.drop_position
    end

    return add_position(entity_center(entity), direction_vector(entity), -1.2)
end

local function draw_inserter_icon(objects, player, entity)
    local pickup = inserter_pickup_position(entity)
    local drop = inserter_drop_position(entity)
    local vector = normalize({x = drop.x - pickup.x, y = drop.y - pickup.y})
    local center = entity_center(entity)
    local from = add_position(center, vector, -0.36)
    local to = add_position(center, vector, 0.3)
    local options = render_options(player, entity)
    local color = ghost_color(entity, {r = 1, g = 0.88, b = 0.02, a = 0.68})

    push(objects, rendering.draw_line{
        surface = options.surface,
        from = from,
        to = to,
        color = color,
        width = 2,
        dash_length = options.is_ghost and GHOST_DASH_LENGTH or nil,
        gap_length = options.is_ghost and GHOST_GAP_LENGTH or nil,
        players = options.players,
        draw_on_ground = options.draw_on_ground,
        time_to_live = options.time_to_live
    })

    draw_arrowhead(objects, player, entity, add_position(center, vector, 0.42), vector, 0.3, color)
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

    if not player_can_see_entity_sprites(player) then
        destroy_player_overlays(player_index)
        return
    end

    destroy_player_overlays(player_index)

    local player_settings = settings.get_player_settings(player)
    local min_size = player_settings["factory-footprints-min-size"].value
    local visible_entities = player.surface.find_entities_filtered{
        area = player_view_area(player),
        type = SUPPORTED_ENTITY_TYPES
    }
    local occluders = {}
    local occlusion_areas = {}

    for _, entity in ipairs(visible_entities) do
        if entity.valid then
            local entity_type = entity_footprint_type(entity)

            if FOOTPRINT_ENTITY_TYPES[entity_type] and box_size(entity.bounding_box) >= min_size then
                occluders[#occluders + 1] = entity
                occlusion_areas[#occlusion_areas + 1] = occlusion_area(entity)
            end
        end
    end

    local merged_areas = merge_nearby_areas(occlusion_areas)
    local objects = {}
    local rendered_entities = {}

    local function draw_once(entity)
        if entity.valid and not rendered_entities[entity] then
            rendered_entities[entity] = true
            draw_entity_overlays(objects, player, entity, min_size)
        end
    end

    for _, area in ipairs(merged_areas) do
        local entities = player.surface.find_entities_filtered{
            area = area,
            type = SUPPORTED_ENTITY_TYPES
        }

        for _, entity in ipairs(entities) do
            draw_once(entity)
        end
    end

    -- An occluder's footprint does not necessarily intersect its northward band,
    -- so ensure every building that generated a band is outlined.
    for _, entity in ipairs(occluders) do
        draw_once(entity)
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

script.on_event(defines.events.on_built_entity, function(event)
    refresh_player_overlays(event.player_index)
end)

script.on_nth_tick(REFRESH_TICKS, function()
    init_storage()

    for player_index in pairs(storage.enabled_players) do
        refresh_player_overlays(player_index)
    end
end)

script.on_event(defines.events.on_runtime_mod_setting_changed, function(event)
    if event.setting ~= "factory-footprints-min-size" then
        return
    end

    if event.player_index then
        refresh_player_overlays(event.player_index)
    end
end)
