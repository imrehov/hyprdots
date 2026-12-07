-- Wallust still writes its existing Hyprland palette template.
local colors = {}
local path = os.getenv("HOME") .. "/.config/hypr/wallust/wallust-hyprland.conf"
for line in io.lines(path) do
    local name, color = line:match("^%s*%$(%w+)%s*=%s*(%a+%(%x+%))")
    if name then colors[name] = color end
end
for _, name in ipairs({"color0", "color10", "color12", "color15"}) do
    assert(colors[name], "Missing Wallust color: " .. name)
end
return colors
