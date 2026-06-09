local SCREENSHOT_PATH = "factory-footprints-scenario.png"
local SETUP_AREA = {{-24, -16}, {24, 16}}

local function entity_exists(name)
    return prototypes.entity[name] ~= nil
end

local function clear_area(surface)
    for _, entity in pairs(surface.find_entities_filtered{area = SETUP_AREA}) do
        if entity.valid and entity.name ~= "character" then
            entity.destroy()
        end
    end

    surface.destroy_decoratives{area = SETUP_AREA}

    local tiles = {}
    for x = SETUP_AREA[1][1], SETUP_AREA[2][1] do
        for y = SETUP_AREA[1][2], SETUP_AREA[2][2] do
            tiles[#tiles + 1] = {name = "grass-1", position = {x, y}}
        end
    end

    surface.set_tiles(tiles, true)
end

local function create_entity(surface, name, position, direction)
    if not entity_exists(name) then
        return nil
    end

    return surface.create_entity{
        name = name,
        position = position,
        direction = direction,
        force = "player",
        raise_built = true
    }
end

local function create_first_available_entity(surface, names, position, direction)
    for _, name in pairs(names) do
        local entity = create_entity(surface, name, position, direction)
        if entity then
            return entity
        end
    end
end

local function create_underground_belt(surface, position, direction, belt_to_ground_type)
    if not entity_exists("underground-belt") then
        return nil
    end

    return surface.create_entity{
        name = "underground-belt",
        position = position,
        direction = direction,
        type = belt_to_ground_type,
        force = "player",
        raise_built = true
    }
end

local function create_ghost(surface, name, position, direction)
    if not entity_exists(name) then
        return nil
    end

    return surface.create_entity{
        name = "entity-ghost",
        inner_name = name,
        position = position,
        direction = direction,
        force = "player",
        expires = false
    }
end

local function build_layout(surface)
    clear_area(surface)

    create_first_available_entity(surface, {
        "research-center-mk01",
        "genlab-mk01",
        "lab"
    }, {-8, -2})

    create_first_available_entity(surface, {
        "genlab-mk01",
        "prandium-lab-mk01",
        "assembling-machine-2",
        "assembling-machine-1"
    }, {8, -1})

    create_first_available_entity(surface, {
        "assembling-machine-2",
        "assembling-machine-1",
        "stone-furnace"
    }, {-17, 0})

    for _, x in pairs{-18, -17, -16, -15, -14, -13, -12, -11, -10} do
        create_entity(surface, "transport-belt", {x, 6}, defines.direction.east)
    end

    create_underground_belt(surface, {-9, 6}, defines.direction.east, "input")
    create_underground_belt(surface, {-6, 6}, defines.direction.east, "output")

    for _, x in pairs{-5, -4, -3, -2, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12} do
        create_entity(surface, "transport-belt", {x, 6}, defines.direction.east)
    end

    create_entity(surface, "splitter", {0, 6}, defines.direction.east)

    for _, x in pairs{-17, -14, -10, -8, -4, 5, 8, 11} do
        create_entity(surface, "fast-inserter", {x, 5}, defines.direction.north)
    end

    for _, x in pairs{-2, -1, 0} do
        create_entity(surface, "pipe", {x, -7})
    end

    create_entity(surface, "pipe-to-ground", {1, -7}, defines.direction.east)
    create_entity(surface, "pipe-to-ground", {5, -7}, defines.direction.west)

    for _, x in pairs{6, 7, 8, 9, 10, 11} do
        create_entity(surface, "pipe", {x, -7})
    end

    create_entity(surface, "pipe-to-ground", {12, -7}, defines.direction.east)
    create_entity(surface, "pipe-to-ground", {12, -2}, defines.direction.north)
    create_entity(surface, "small-electric-pole", {-13, 2})
    create_entity(surface, "small-electric-pole", {-3, 2})
    create_entity(surface, "medium-electric-pole", {10, 3})

    create_ghost(surface, "assembling-machine-2", {-10, 10})

    for _, x in pairs{-5, -4, -3} do
        create_ghost(surface, "transport-belt", {x, 10}, defines.direction.east)
    end

    create_ghost(surface, "splitter", {-1, 10}, defines.direction.east)
    create_ghost(surface, "transport-belt", {1, 10}, defines.direction.east)
    create_ghost(surface, "transport-belt", {2, 10}, defines.direction.east)
    create_ghost(surface, "underground-belt", {4, 10}, defines.direction.east)
    create_ghost(surface, "underground-belt", {8, 10}, defines.direction.east)
    create_ghost(surface, "transport-belt", {9, 10}, defines.direction.east)

    for _, y in pairs{7, 8, 9, 10} do
        create_ghost(surface, "transport-belt", {13, y}, defines.direction.south)
    end

    create_ghost(surface, "fast-inserter", {-8, 9}, defines.direction.north)
    create_ghost(surface, "fast-inserter", {-6, 10}, defines.direction.east)
    create_ghost(surface, "fast-inserter", {11, 10}, defines.direction.west)
    create_ghost(surface, "long-handed-inserter", {13, 7}, defines.direction.south)

    create_ghost(surface, "pipe", {-17, -8})
    create_ghost(surface, "pipe-to-ground", {-16, -8}, defines.direction.east)
    create_ghost(surface, "pipe-to-ground", {-12, -8}, defines.direction.west)
    create_ghost(surface, "pipe", {-11, -8})
    create_ghost(surface, "pipe-to-ground", {15, -3}, defines.direction.south)
    create_ghost(surface, "pipe-to-ground", {15, 1}, defines.direction.north)

    create_ghost(surface, "small-electric-pole", {-17, -4})
    create_ghost(surface, "medium-electric-pole", {-14, -4})
end

local function enable_footprints(player)
    if remote.interfaces["factory-footprints"] and remote.interfaces["factory-footprints"]["set_player_enabled"] then
        remote.call("factory-footprints", "set_player_enabled", player.index, true)
    end
end

local function setup_player(player)
    local surface = game.surfaces.nauvis or game.surfaces[1]

    surface.request_to_generate_chunks({0, 0}, 3)
    surface.force_generate_chunk_requests()
    surface.always_day = true

    build_layout(surface)

    player.teleport({-2, 1}, surface)
    if player.character then
        player.character.destructible = false
    end
    player.game_view_settings.show_entity_info = true

    enable_footprints(player)
end

local function take_screenshot()
    local player = game.get_player(1)
    if not player or not player.connected then
        return
    end

    if remote.interfaces["factory-footprints"] and remote.interfaces["factory-footprints"]["refresh_player"] then
        remote.call("factory-footprints", "refresh_player", player.index)
    end

    game.take_screenshot{
        player = player,
        position = {-2, 1},
        resolution = {1600, 900},
        zoom = 0.8,
        show_gui = false,
        show_entity_info = true,
        anti_alias = true,
        path = SCREENSHOT_PATH
    }

    storage.screenshot_taken = true
    game.print("Factory Footprints screenshot requested: script-output/" .. SCREENSHOT_PATH)
end

script.on_init(function()
    storage.screenshot_taken = false
end)

script.on_event(defines.events.on_player_created, function(event)
    local player = game.get_player(event.player_index)
    if player then
        setup_player(player)
    end
end)

script.on_event(defines.events.on_player_joined_game, function(event)
    local player = game.get_player(event.player_index)
    if player then
        setup_player(player)
    end
end)

script.on_nth_tick(30, function(event)
    if storage.screenshot_taken or event.tick < 120 then
        return
    end

    take_screenshot()
end)
