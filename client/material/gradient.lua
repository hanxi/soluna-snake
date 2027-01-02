-- Adapted from hanxi/soluna_playground (Apache-2.0). Pack eight masks per target.
local render = require "soluna.render"
local matext = require "soluna.material.ext"
local gradient = require "snake.material.gradient"

local ctx = ...
gradient.set_material_id(ctx.id)

local instances = render.buffer {
	type = "vertex",
	label = "snake-gradient-instance",
	size = gradient.instance_size * ctx.settings.draw_instance,
}
local bindings = render.bindings()
bindings:vbuffer(0, instances)
bindings:view(0, ctx.views.storage)
bindings:sampler(0, render.sampler {
	min_filter = "linear", mag_filter = "linear",
	wrap_u = "edge", wrap_v = "edge",
})

return {
	name = "gradient",
	cobj = matext.new {
		id = ctx.id,
		instance_size = gradient.instance_size,
		inst_buffer = instances,
		transient_buffer = ctx.transient_buffer,
		bindings = bindings,
		uniform_slot = 0,
		sr_buffer = ctx.sr_buffer,
		sprite_bank = ctx.bank_ptr,
		texture_view_slot = 1,
		hooks = gradient.hooks,
		label = "snake-gradient-pipeline",
	},
}
