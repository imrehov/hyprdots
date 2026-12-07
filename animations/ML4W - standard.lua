-- Ported from animations/ML4W - standard.conf.
hl.config({ ["animations.enabled"] = true })
hl.curve("myBezier", { type = "bezier", points = { {0.05, 0.9}, {0.1, 1.05} } })
hl.animation({ leaf = "windows", enabled = 1, speed = 7, bezier = "myBezier" })
hl.animation({ leaf = "windowsOut", enabled = 1, speed = 7, bezier = "default", style = "popin 80%" })
hl.animation({ leaf = "border", enabled = 1, speed = 10, bezier = "default" })
hl.animation({ leaf = "borderangle", enabled = 1, speed = 8, bezier = "default" })
hl.animation({ leaf = "fade", enabled = 1, speed = 7, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = 1, speed = 6, bezier = "default" })
