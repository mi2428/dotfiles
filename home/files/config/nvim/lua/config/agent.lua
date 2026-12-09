local M = {}

local function detect()
	local override = vim.env.DOTFILES_AI_BACKEND
	if override == "herdr" or override == "rex" then
		return override
	end

	-- The innermost environment wins: Neovim running in Herdr inside a Rex
	-- pane still sends to Herdr, which is the surface the user sees.
	if vim.env.HERDR_ENV == "1" then
		return "herdr"
	end

	if (vim.env.REX_BLOCK and vim.env.REX_BLOCK ~= "")
		or (vim.env.REX_SERVER and vim.env.REX_SERVER ~= "")
		or (vim.env.REX_BIN_DIR and vim.env.REX_BIN_DIR ~= "")
	then
		return "rex"
	end

	return nil, "Not inside a Herdr or Rex terminal"
end

local function provider()
	local name, err = detect()
	if not name then
		return nil, err
	end

	local module = name == "herdr" and "config.herdr" or "config.agent_rex"
	local ok, loaded = pcall(require, module)
	if not ok then
		return nil, string.format("Failed to load the %s backend: %s", name, loaded)
	end
	return loaded
end

local function run(action)
	local backend, err = provider()
	if not backend then
		vim.notify(err, vim.log.levels.ERROR, { title = "AI agent" })
		return
	end
	backend[action]()
end

function M.prompt_selection()
	run("prompt_selection")
end

function M.select_agent()
	run("select_agent")
end

M._test = {
	detect = detect,
	provider = provider,
}

return M
