local dotfiles_root = assert(vim.env.DOTFILES_ROOT, "DOTFILES_ROOT is required")
local nvim_root = vim.fs.joinpath(dotfiles_root, "home/files/config/nvim")
local other_root = vim.fs.joinpath(vim.env.TMPDIR or "/tmp", "rex-test/other-project")

vim.opt.runtimepath:prepend(nvim_root)
package.path = table.concat({
	vim.fs.joinpath(nvim_root, "lua/?.lua"),
	vim.fs.joinpath(nvim_root, "lua/?/init.lua"),
	package.path,
}, ";")

local notifications = {}
vim.notify = function(message, level, opts)
	notifications[#notifications + 1] = { message = message, level = level, opts = opts }
end

local select_calls = {}
vim.ui.select = function(items, opts, on_choice)
	select_calls[#select_calls + 1] = {
		items = items,
		prompt = opts.prompt,
		labels = vim.tbl_map(opts.format_item, items),
	}
	on_choice(items[1])
end
package.loaded["snacks"] = nil

local current_session = {
	session_id = "session:current",
	label = "current",
	active_window_id = "window:1",
	windows = {
		{ window_id = "window:1", focused_block_id = "block:self" },
	},
}

local other_session = {
	session_id = "session:other",
	label = "other",
	active_window_id = "window:2",
	windows = {
		{ window_id = "window:2", focused_block_id = "block:claude" },
	},
}

local current_blocks = {
	{
		block_id = "block:self",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
	{
		block_id = "block:omp",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
	{
		block_id = "block:shell",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
}

local other_blocks = {
	{
		block_id = "block:claude",
		creator_name = "com.superlogical.terminal",
		window_id = "window:2",
	},
}

local state = {
	process = {
		["block:self"] = { foreground = { name = "nvim", argv0 = "nvim", cwd = dotfiles_root } },
		["block:omp"] = { foreground = { name = "omp", argv0 = "omp", cwd = dotfiles_root } },
		["block:shell"] = { foreground = { name = "fish", argv0 = "-fish", cwd = dotfiles_root } },
		["block:claude"] = { foreground = { name = "node", argv0 = "node", cwd = other_root } },
	},
	records = {
		["block:omp"] = {
			records = {
				{ program = "omp", cwd = dotfiles_root, command = { "/opt/homebrew/bin/omp", "--restore" } },
			},
		},
		["block:claude"] = {
			records = {
				{ program = "claude", cwd = other_root, command = { "/usr/local/bin/claude", "--resume" } },
			},
		},
	},
	title = {
		["block:self"] = { title = "nvim" },
		["block:omp"] = { title = "π > selection send" },
		["block:shell"] = { title = "~" },
		["block:claude"] = { title = "Claude Code" },
	},
	modes = {
		["block:omp"] = true,
	},
	sent = {},
	entered = {},
}

local function ok(value)
	return { code = 0, stdout = vim.json.encode(value), stderr = "" }
end

local function fail(message)
	return { code = 1, stdout = "", stderr = message }
end

local system_calls = {}
vim.system = function(command, opts)
	system_calls[#system_calls + 1] = { command = command, opts = opts }
	local sub = command[2]

	if sub == "ls" then
		return {
			wait = function()
				return ok({
					sessions = {
						{ session_id = current_session.session_id, label = current_session.label },
						{ session_id = other_session.session_id, label = other_session.label },
					},
				})
			end,
		}
	end

	if sub == "session" and command[3] == "inspect" then
		local id = command[4]
		if id == current_session.session_id or id == "block:self" then
			return { wait = function()
				return ok(current_session)
			end }
		end
		if id == other_session.session_id then
			return { wait = function()
				return ok(other_session)
			end }
		end
		return { wait = function()
			return fail("session not found")
		end }
	end

	if sub == "block" then
		local action = command[3]
		if action == "ls" then
			local session_id = command[5]
			local blocks = session_id == current_session.session_id and current_blocks or other_blocks
			return { wait = function()
				return ok({ blocks = blocks })
			end }
		end
		if action == "inspect" then
			return { wait = function()
				return ok({ session_id = current_session.session_id, block = { block_id = command[4] } })
			end }
		end
		if action == "call" then
			local block_id = command[5]
			local method = command[6]
			if method == "process" then
				local process = state.process[block_id]
				return { wait = function()
					return process and ok(process) or fail("process unavailable")
				end }
			end
			if method == "program_resume_records" then
				local records = state.records[block_id]
				return { wait = function()
					return records and ok(records) or ok({ records = {} })
				end }
			end
			if method == "title" then
				local title = state.title[block_id]
				return { wait = function()
					return title and ok(title) or ok({ title = "" })
				end }
			end
			if method == "modes" then
				return { wait = function()
					return ok({
						modes = {
							{ name = "bracketed_paste", number = 2004, set = state.modes[block_id] == true },
						},
					})
				end }
			end
		end
	end

	if sub == "send" then
		state.sent[#state.sent + 1] = { block_id = command[4], stdin = opts and opts.stdin }
		return { wait = function()
			return ok({})
		end }
	end

	if sub == "send-key" then
		state.entered[#state.entered + 1] = { block_id = command[4], key = command[5] }
		return { wait = function()
			return ok({})
		end }
	end

	return { wait = function()
		return fail("unexpected command: " .. table.concat(command, " "))
	end }
end

vim.env.REX_CLI = "/bin/echo"
vim.env.REX_BLOCK = "block:self"

local agent = require("config.agent_rex")

-- REX_CLI may be unset in a real Rex terminal; the bin directory must still be
-- searched even when the first candidate is nil.
local bin_dir = vim.fn.tempname()
vim.fn.mkdir(bin_dir, "p")
vim.uv.fs_symlink("/bin/echo", vim.fs.joinpath(bin_dir, "rex"))
vim.env.REX_CLI = nil
vim.env.REX_BIN_DIR = bin_dir
agent._test.reset_bin()
assert(agent._test.rex_bin() == vim.fs.joinpath(bin_dir, "rex"), "REX_BIN_DIR must provide the CLI")
vim.fn.delete(bin_dir, "rf")

vim.env.REX_CLI = "/bin/echo"
vim.env.REX_BIN_DIR = nil
agent._test.reset_bin()
agent._test.reset()

local targets = assert(agent._test.list())
assert(#targets == 2, "agents from every session must be listed")
local omp = targets[1]
assert(targets[2].id == "block:claude", "the other session's agent must be listed too")
assert(omp.id == "block:omp", "OMP block id must be preserved")
assert(omp.agent == "omp", "OMP process must map to the OMP agent")
assert(omp.name == "OMP", "OMP display name missing")
assert(omp.session_id == current_session.session_id, "current session must be carried")
assert(omp.session_label == "current", "current session label must be carried")
assert(omp.cwd == dotfiles_root, "OMP cwd must come from program resume records")
assert(omp.title == "π > selection send", "terminal title must be carried")
assert(omp.focused == false, "only the session's focused block is marked focused")

local label = agent._test.format(omp, nil)
assert(label:find("OMP", 1, true), "label must name the agent")
assert(label:find("session current", 1, true), "label must name the session")
assert(label:find("π > selection send", 1, true), "label must include the title")
assert(label:find("block:omp", 1, true), "label must include the block id")

local chosen
agent._test.choose({ omp }, "file:a", "a.lua", dotfiles_root, function(target)
	chosen = target
end)
assert(chosen == omp, "single candidate must be chosen")
assert(#select_calls == 1, "chooser must be shown")
assert(select_calls[1].prompt:find("a.lua", 1, true), "chooser prompt must mention the file")
assert(select_calls[1].labels[1]:find("OMP", 1, true), "chooser label must name the agent")
assert(agent._test.signature(omp).block_id == "block:omp", "selection must be remembered by signature")

-- The remembered agent for a file must sort first and carry the marker even
-- when another agent in the same project is listed.
local claude_same_root = vim.deepcopy(targets[2])
claude_same_root.cwd = dotfiles_root
agent._test.choose({ claude_same_root, omp }, "file:a", "a.lua", dotfiles_root, function() end)
local remembered_choice = select_calls[#select_calls]
assert(remembered_choice.items[1].id == "block:omp", "remembered agent must sort first")
assert(remembered_choice.labels[1]:sub(1, 1) == ">", "remembered agent must carry the marker")

state.modes["block:omp"] = true
state.sent = {}
state.entered = {}
local sent, warning = agent._test.send(omp, "hello\nworld\n")
assert(sent == true, "send must succeed")
assert(warning == nil, "bracketed paste must not warn")
assert(#state.sent == 1, "one send call expected")
assert(state.sent[1].stdin == "\27[200~hello\nworld\27[201~", "body must be sent as bracketed paste via stdin")
assert(#state.entered == 1 and state.entered[1].key == "enter", "Enter must be pressed after the paste")
assert(
	vim.iter(system_calls):any(function(call)
		return call.command[2] == "send" and call.opts and call.opts.stdin ~= nil
	end),
	"send body must travel through stdin"
)

state.modes["block:omp"] = false
state.sent = {}
state.entered = {}
local sent_plain, plain_warning = agent._test.send(omp, "hello\nworld")
assert(sent_plain == true, "fallback send must succeed")
assert(plain_warning and plain_warning:find("one line", 1, true), "fallback must explain the one-line send")
assert(state.sent[1].stdin == "hello world", "fallback must collapse newlines")

state.process["block:omp"] = { foreground = { name = "fish", argv0 = "-fish", cwd = dotfiles_root } }
-- Leave the resume record and title as OMP: a finished agent must not turn a
-- shell prompt back into a send target.
state.modes["block:omp"] = true
state.sent = {}
state.entered = {}
local stale_ok, stale_err = agent._test.send(omp, "must not send")
assert(not stale_ok, "changed pane must fail closed")
assert(stale_err and stale_err:find("running something else", 1, true), "stale pane must explain the change")
assert(#state.sent == 0, "stale pane must not receive input")
assert(#state.entered == 0, "stale pane must not receive Enter")

assert(
	agent._test.program_key({ foreground = { name = "node" } }, { records = { { program = "claude" } } }, nil)
		== "claude",
	"program resume records must identify a wrapped agent"
)
assert(
	agent._test.program_key({ foreground = { name = "node" } }, nil, "Claude Code") == "claude",
	"title must identify a wrapped agent"
)
assert(
	agent._test.program_key({ foreground = { name = "fish" } }, nil, "claude docs") == nil,
	"a project title must not masquerade as an agent"
)
assert(
	agent._test.program_key(
		{ foreground = { name = "fish" } },
		{ records = { { program = "claude" } } },
		"Claude Code"
	) == nil,
	"a stale resume record must not masquerade as a live agent"
)

-- Other sessions stay visible even when the current one has no agent.
current_blocks = {
	{
		block_id = "block:self",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
	{
		block_id = "block:shell",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
}
local cross_session = assert(agent._test.list())
assert(#cross_session == 1, "other session must be scanned as a fallback")
assert(cross_session[1].id == "block:claude", "other session agent must be found")
assert(cross_session[1].session_label == "other", "other session label must be carried")

local claude_label = agent._test.format(cross_session[1], nil)
assert(claude_label:find("Claude Code", 1, true), "wrapped Claude must be labeled")
assert(claude_label:find("session other", 1, true), "other session must appear in the label")

-- A tmux server can keep a dead REX_BLOCK. Scanning every session must still
-- find the live agent panes.
state.process["block:omp"] = { foreground = { name = "omp", argv0 = "omp", cwd = dotfiles_root } }
state.records["block:omp"] = {
	records = {
		{ program = "omp", cwd = dotfiles_root, command = { "/opt/homebrew/bin/omp", "--restore" } },
	},
}
state.title["block:omp"] = { title = "π > selection send" }
vim.env.REX_BLOCK = "block:stale"
current_blocks = {
	{
		block_id = "block:self",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
	{
		block_id = "block:omp",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
	{
		block_id = "block:shell",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
}
local stale_session_targets = assert(agent._test.list())
local ids = vim.tbl_map(function(target)
	return target.id
end, stale_session_targets)
assert(vim.tbl_contains(ids, "block:omp"), "stale REX_BLOCK must still find the current session agent")
assert(vim.tbl_contains(ids, "block:claude"), "stale REX_BLOCK must still find other session agents")
vim.env.REX_BLOCK = "block:self"

-- Full visual-selection flow: buffer marks -> picker -> question -> send.
state.process["block:omp"] = { foreground = { name = "omp", argv0 = "omp", cwd = dotfiles_root } }
state.records["block:omp"] = {
	records = {
		{ program = "omp", cwd = dotfiles_root, command = { "/opt/homebrew/bin/omp", "--restore" } },
	},
}
state.title["block:omp"] = { title = "π > selection send" }
state.modes["block:omp"] = true
state.sent = {}
state.entered = {}
current_blocks = {
	{
		block_id = "block:self",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
	{
		block_id = "block:omp",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
	{
		block_id = "block:shell",
		creator_name = "com.superlogical.terminal",
		window_id = "window:1",
	},
}

local input_calls = {}
vim.ui.input = function(opts, on_confirm)
	input_calls[#input_calls + 1] = opts
	on_confirm("why?")
end

vim.api.nvim_buf_set_lines(0, 0, -1, false, { "alpha", "beta", "gamma" })
vim.fn.setpos("'<", { 0, 1, 1, 0 })
vim.fn.setpos("'>", { 0, 2, 3, 0 })

agent.prompt_selection()

assert(#input_calls == 1, "question prompt must be shown")
assert(input_calls[1].prompt:find("OMP", 1, true), "question prompt must name the agent")
assert(#state.sent == 1, "full flow must send once")
local body = state.sent[1].stdin
assert(body:sub(1, #"\27[200~Selection from @") == "\27[200~Selection from @", "full flow must send context as a paste")
assert(body:find("alpha", 1, true), "selection must include the first line")
assert(body:find("bet", 1, true) and not body:find("beta", 1, true), "selection must honor the end column")
assert(body:find("Question:\nwhy?", 1, true), "question must follow the selection")
assert(#state.entered == 1 and state.entered[1].key == "enter", "full flow must press Enter")

vim.env.REX_CLI = nil
vim.env.REX_BLOCK = nil

print("rex agent selection: ok")
