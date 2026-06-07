data:extend{
    {
        type = "shortcut",
        name = "factory-footprints-toggle",
        action = "lua",
        icon = "__factory-footprints__/placeholder.png",
        icon_size = 64,
        small_icon = "__factory-footprints__/placeholder.png",
        small_icon_size = 64,
        toggleable = true,
        order = "b[blueprints]-f[factory-footprints]"
    },
    {
        type = "custom-input",
        name = "factory-footprints-toggle-input",
        key_sequence = "CONTROL + SHIFT + P",
        action = "lua",
        order = "b[blueprints]-f[factory-footprints]"
    }
}
