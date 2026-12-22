-- Regras de janelas e layers
-- See https://wiki.hypr.land/Configuring/Basics/Window-Rules/

local suppressMaximizeRule = hl.window_rule({
	-- Ignore maximize requests from all apps. You'll probably like this.
	name = "suppress-maximize-events",
	match = { class = ".*" },

	suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

hl.window_rule({
	-- Fix some dragging issues with XWayland
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},

	no_focus = true,
})

-- Layer rules also return a handle.
-- local overlayLayerRule = hl.layer_rule({
--     name  = "no-anim-overlay",
--     match = { namespace = "^my-overlay$" },
--     no_anim = true,
-- })
-- overlayLayerRule:set_enabled(false)

-- Hyprland-run windowrule
hl.window_rule({
	name = "move-hyprland-run",
	match = { class = "hyprland-run" },

	move = "20 monitor_h-120",
	float = true,
})

-- Barra eww (sakura): blur atrás da barra e dos popups, respeitando os cantos arredondados
hl.layer_rule({
	name = "eww-blur",
	match = { namespace = "^eww-(bar|popup|dock)$" },
	blur = true,
	ignore_alpha = 0.3,
})

-- Dock: sobe deslizando de baixo ao aparecer e desce ao sumir
hl.layer_rule({
	name = "eww-dock-slide",
	match = { namespace = "^eww-dock$" },
	animation = "slide bottom",
})
