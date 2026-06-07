local SCREENSHOT_PATH = "factory-footprints-scenario.png"
local SETUP_AREA = {{-18, -12}, {18, 12}}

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
    return surface.create_entity{
        name = name,
        position = position,
        direction = direction,
        force = "player",
        raise_built = true
    }
end

local function build_layout(surface)
    clear_area(surface)

    create_entity(surface, "assembling-machine-1", {-5, -1})
    create_entity(surface, "stone-furnace", {-1, -1})
    create_entity(surface, "lab", {3, -1})
    create_entity(surface, "electric-mining-drill", {7, -1})

    local belt_positions = {-7, -6, -5, -4, -1, 0, 2, 3, 5, 6, 7}
    for _, x in pairs(belt_positions) do
        create_entity(surface, "transport-belt", {x, 4}, defines.direction.east)
    end

    create_entity(surface, "splitter", {-2, 4}, defines.direction.east)
    create_entity(surface, "underground-belt", {1, 4}, defines.direction.east)
    create_entity(surface, "underground-belt", {4, 4}, defines.direction.east)
    create_entity(surface, "burner-inserter", {-5, 2}, defines.direction.south)
    create_entity(surface, "pipe", {7, 2})
    create_entity(surface, "pipe-to-ground", {9, 2}, defines.direction.east)
    create_entity(surface, "small-electric-pole", {0, 2})

    surface.create_entity{
        name = "entity-ghost",
        inner_name = "assembling-machine-2",
        position = {-9, -1},
        force = "player",
        expires = false
    }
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

    player.teleport({0, 0}, surface)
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
        position = {0, 0},
        resolution = {1600, 900},
        zoom = 1,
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
