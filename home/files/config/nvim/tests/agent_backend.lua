local dotfiles_root = assert(vim.env.DOTFILES_ROOT, "DOTFILES_ROOT is required")
local nvim_root = vim.fs.joinpath(dotfiles_root, "home/files/config/nvim")

vim.opt.runtimepath:prepend(nvim_root)
package.path = table.concat({
	vim.fs.joinpath(nvim_root, "lua/?.lua"),
	vim.fs.joinpath(nvim_root, "lua/?/init.lua"),
	package.path,
}, ";")

local agent = require("config.agent")
local detect = agent._test.detect

local saved = {
	HERDR_ENV = vim.env.HERDR_ENV,
	REX_BLOCK = vim.env.REX_BLOCK,
	REX_SERVER = vim.env.REX_SERVER,
	REX_BIN_DIR = vim.env.REX_BIN_DIR,
	DOTFILES_AI_BACKEND = vim.env.DOTFILES_AI_BACKEND,
}

vim.env.HERDR_ENV = nil
vim.env.REX_BLOCK = nil
vim.env.REX_SERVER = nil
vim.env.REX_BIN_DIR = nil
vim.env.DOTFILES_AI_BACKEND = nil

local backend, err = detect()
assert(backend == nil, "neither terminal must not select a backend")
assert(err and err:find("Herdr", 1, true), "missing backend must explain the terminals")

vim.env.REX_BLOCK = "block:self"
assert(detect() == "rex", "REX_BLOCK must select Rex")

vim.env.REX_BLOCK = nil
vim.env.REX_SERVER = "unix:///tmp/rex-test.sock"
assert(detect() == "rex", "REX_SERVER must select Rex when REX_BLOCK is missing")
vim.env.REX_SERVER = nil
vim.env.REX_BLOCK = "block:self"

vim.env.HERDR_ENV = "1"
assert(detect() == "herdr", "HERDR_ENV must win inside a nested Herdr pane")

vim.env.DOTFILES_AI_BACKEND = "rex"
assert(detect() == "rex", "explicit override must win")

vim.env.DOTFILES_AI_BACKEND = "herdr"
assert(detect() == "herdr", "explicit Herdr override must win")

vim.env.DOTFILES_AI_BACKEND = "bogus"
assert(detect() == "herdr", "unknown override must fall back to environment detection")

local rex = assert(agent._test.provider())
assert(type(rex.prompt_selection) == "function", "Rex provider must expose prompt_selection")
assert(type(rex.select_agent) == "function", "Rex provider must expose select_agent")

vim.env.HERDR_ENV = nil
vim.env.DOTFILES_AI_BACKEND = nil
local resolved = assert(agent._test.provider())
assert(resolved == require("config.agent_rex"), "Rex provider must be the Rex backend")

vim.env.HERDR_ENV = "1"
local herdr = assert(agent._test.provider())
assert(herdr == require("config.herdr"), "Herdr provider must be the Herdr backend")

local dispatched = {}
package.loaded["config.agent_rex"] = {
	prompt_selection = function()
		dispatched.prompt = "rex"
	end,
	select_agent = function()
		dispatched.select = "rex"
	end,
}
vim.env.HERDR_ENV = nil
vim.env.REX_BLOCK = "block:self"
vim.env.DOTFILES_AI_BACKEND = nil
agent.prompt_selection()
agent.select_agent()
assert(dispatched.prompt == "rex", "prompt_selection must reach the Rex backend")
assert(dispatched.select == "rex", "select_agent must reach the Rex backend")

vim.env.HERDR_ENV = saved.HERDR_ENV
vim.env.REX_BLOCK = saved.REX_BLOCK
vim.env.REX_SERVER = saved.REX_SERVER
vim.env.REX_BIN_DIR = saved.REX_BIN_DIR
vim.env.DOTFILES_AI_BACKEND = saved.DOTFILES_AI_BACKEND

print("agent backend selection: ok")
