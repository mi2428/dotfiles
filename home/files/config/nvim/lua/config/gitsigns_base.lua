local M = {}

local active = false

local function notify(message, level)
	vim.notify(message, level or vim.log.levels.INFO)
end

function M.toggle()
	local gitsigns = require("gitsigns")

	if active then
		gitsigns.reset_base(true)
		active = false
		notify("Git signs diff against the index")
		return
	end

	local merge_base, err = require("config.git_diff_context").branch_merge_base(0)
	if not merge_base then
		notify(("Unable to compute the branch merge-base: %s"):format(err or "unknown error"), vim.log.levels.WARN)
		return
	end

	gitsigns.change_base(merge_base, true)
	active = true
	notify(("Git signs diff against the branch merge-base %s"):format(merge_base:sub(1, 12)))
end

return M
