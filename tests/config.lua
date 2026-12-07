-- Run from ~/.config/hypr with: lua tests/config.lua
package.path = "./?.lua;" .. package.path
local binds, config, events, commands, windows, dispatched = {}, {}, {}, {}, {}, {}
local rule_count, layer_count, bind_count = 0, 0, 0
local function dispatcher(name)
    return function(args) return { name = name, args = args } end
end
local function namespace(prefix)
    return setmetatable({}, { __index = function(_, name) return dispatcher(prefix .. name) end })
end
hl = {
    dsp = setmetatable({ window = namespace("window."), group = namespace("group."), workspace = namespace("workspace.") },
        { __index = function(_, name) return dispatcher(name) end }),
    bind = function(keys, action, opts)
        bind_count = bind_count + 1
        binds[keys] = { action = action, opts = opts or {} }
    end,
    config = function(values) for key, value in pairs(values) do config[key] = value end end,
    on = function(name, callback) events[#events + 1] = { name, callback } end,
    exec_cmd = function(cmd) commands[#commands + 1] = cmd end,
    dispatch = function(action) dispatched[#dispatched + 1] = action end,
    get_config = function(key) return config[key] end,
    get_active_workspace = function() return "1" end,
    get_workspace_windows = function() return windows end,
    window_rule = function() rule_count = rule_count + 1 end,
    layer_rule = function() layer_count = layer_count + 1 end,
    env = function() end, device = function() end, monitor = function() end,
    curve = function() end, animation = function() end,
}
dofile("hyprland.lua")
assert(rule_count == 89 and layer_count == 3 and bind_count == 143)
assert(config["input.kb_layout"] == "hu")
assert(config["general.gaps_in"] == 2 and config["general.gaps_out"] == 4)
assert(config["decoration.shadow.color"] == require("wallust.colors").color12)
for i = 10, 19 do
    assert(binds["SUPER + code:" .. i].action.args.workspace == tostring(i - 9))
    assert(binds["SUPER + SHIFT + code:" .. i].action.args.follow == true)
    assert(binds["SUPER + CTRL + code:" .. i].action.args.follow == false)
end
assert(binds["SUPER + mouse:272"].action.name == "window.drag")
assert(binds["SUPER + mouse:273"].action.name == "window.resize")
assert(binds.xf86audioraisevolume.opts.locked and binds.xf86audioraisevolume.opts.repeating)
assert(binds["SUPER + Return"].action.args == "kitty")
assert(binds["SUPER + E"].action.args == "thunar")
assert(#commands == 0, "Startup commands must not run during reload")
for _, event in ipairs(events) do
    assert(event[1] == "hyprland.start")
    event[2]()
end
assert(#commands == 12)
assert(commands[2] == "$HOME/.config/hypr/scripts/Wallpaper.sh --startup")
config["cursor.zoom_factor"] = 0.5
binds["SUPER + ALT + mouse_down"].action()
assert(config["cursor.zoom_factor"] == 2)
binds["SUPER + ALT + mouse_up"].action()
assert(config["cursor.zoom_factor"] == 1)
windows = { { floating = true }, { floating = false } }
binds["SUPER + ALT + SPACE"].action()
assert(#dispatched == 2 and dispatched[1].args.action == "enable" and dispatched[2].args.action == "enable")
windows[2].floating = true
dispatched = {}
binds["SUPER + ALT + SPACE"].action()
assert(#dispatched == 2 and dispatched[1].args.action == "disable" and dispatched[2].args.action == "disable")
windows, dispatched = {}, {}
binds["SUPER + ALT + SPACE"].action()
assert(#dispatched == 0)
print("Migration checks passed: bindings, rules, colors, startup, zoom, and all-float toggle")
