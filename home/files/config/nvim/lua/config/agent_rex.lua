local common = require("config.agent_common")

local M = {}

local AGENTS = common.agent_names
local BRACKETED_PASTE = 2004
local PASTE_START = "\27[200~"
local PASTE_END = "\27[201~"

local rex_path

local function notify(message, level)
	common.notify("Rex", message, level)
end

local function command_error(result, fallback)
	local message = vim.trim(result.stderr or "")
	if message == "" then
		message = vim.trim(result.stdout or "")
	end
	return message ~= "" and message or fallback
end

local function rex_bin()
	if rex_path then
		return rex_path
	end

	local candidates = {}
	local function add(path)
		if path and path ~= "" then
			candidates[#candidates + 1] = path
		end
	end
	add(vim.env.REX_CLI)
	add(vim.env.REX_BIN_DIR and vim.fs.joinpath(vim.env.REX_BIN_DIR, "rex"))
	add(vim.fn.exepath("rex"))
	add(vim.fs.joinpath(
		vim.env.HOME,
		"Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
	))

	for _, candidate in ipairs(candidates) do
		if candidate and candidate ~= "" and vim.fn.executable(candidate) == 1 then
			rex_path = candidate
			return rex_path
		end
	end

	return nil, "rex CLI not found; set REX_CLI to its executable path"
end

local function start(args, opts)
	local bin, err = rex_bin()
	if not bin then
		return nil, err
	end

	local command = { bin }
	vim.list_extend(command, args)
	opts = vim.tbl_extend("force", { text = true }, opts or {})
	return vim.system(command, opts)
end

local function decode(handle, err)
	if not handle then
		return nil, err
	end

	local result = handle:wait()
	if result.code ~= 0 then
		return nil, command_error(result, "rex command failed")
	end

	local ok, decoded = pcall(vim.json.decode, result.stdout or "")
	if not ok or type(decoded) ~= "table" then
		return nil, "rex returned invalid JSON"
	end

	return decoded
end

local function json(args)
	local handle, err = start(args)
	return decode(handle, err)
end

local function normalize_program(name)
	if not name or name == "" then
		return nil
	end
	return vim.fs.basename(name):gsub("%.[^.]+$", ""):lower()
end

local function program_key(process, records, title)
	local foreground = process and process.foreground or nil
	local runtime = normalize_program(foreground and foreground.name)
	local argv = normalize_program(foreground and foreground.argv0)

	-- The live process is authoritative. A resume record may outlive the agent
	-- it describes, so it must never turn a shell prompt back into an agent.
	for _, name in ipairs({ runtime, argv }) do
		if name and AGENTS[name] then
			return name
		end
	end

	-- Some CLIs run under a generic runtime. Only then use resume records or
	-- the terminal title, so a project name cannot masquerade as an agent.
	local wrapper = runtime == nil
		or runtime == "node"
		or runtime == "bun"
		or runtime == "python"
		or runtime == "python3"
	if not wrapper then
		return nil
	end

	local record_list = records and records.records or {}
	local has_chosen = false
	for _, record in ipairs(record_list) do
		if record.chosen == true then
			has_chosen = true
			break
		end
	end

	local names = {}
	for _, record in ipairs(record_list) do
		if not has_chosen or record.chosen == true then
			names[#names + 1] = record.program
			for _, word in ipairs(record.command or {}) do
				names[#names + 1] = word
			end
		end
	end

	for _, name in ipairs(names) do
		local key = normalize_program(name)
		if key and AGENTS[key] then
			return key
		end
	end

	local lowered = (title or ""):lower()
	for key in pairs(AGENTS) do
		local needle = key == "cursor-agent" and "cursor%-agent" or key
		if lowered:find(needle) then
			return key
		end
	end
end

local function focused_blocks(session)
	local focused = {}
	for _, window in ipairs(session.windows or {}) do
		if window.window_id == session.active_window_id and window.focused_block_id then
			focused[window.focused_block_id] = true
		end
	end
	return focused
end

local function block_target(block, session, focused, process, records, title)
	local key = program_key(process, records, title and title.title)
	if not key then
		return nil
	end

	local record = records and records.records and records.records[1]
	local foreground = process and process.foreground or nil
	return {
		backend = "rex",
		id = block.block_id,
		agent = key,
		name = AGENTS[key],
		session_id = session.session_id,
		session_label = session.label,
		window_id = block.window_id,
		cwd = (record and record.cwd) or (foreground and foreground.cwd),
		title = title and title.title,
		focused = focused[block.block_id] == true,
		raw = { block = block, process = process, records = records },
	}
end

local function inspect_blocks(blocks, session, self_id)
	-- Only the session holding REX_BLOCK is the one the user is looking at;
	-- another session's active window must not claim the focus marker.
	local focused = self_id and focused_blocks(session) or {}
	local jobs = {}

	for _, block in ipairs(blocks) do
		if block.block_id ~= self_id and block.creator_name == "com.superlogical.terminal" then
			jobs[#jobs + 1] = {
				block = block,
				process = start({ "block", "call", "-b", block.block_id, "process" }),
				records = start({ "block", "call", "-b", block.block_id, "program_resume_records" }),
				title = start({ "block", "call", "-b", block.block_id, "title" }),
			}
		end
	end

	local targets = {}
	for _, job in ipairs(jobs) do
		local process = decode(job.process)
		local records = decode(job.records)
		local title = decode(job.title)
		local target = block_target(job.block, session, focused, process, records, title)
		if target then
			targets[#targets + 1] = target
		end
	end

	return targets
end

local function scan_sessions(exclude_session_id)
	local sessions, err = json({ "ls", "--json" })
	if not sessions then
		return nil, err
	end

	local targets = {}
	for _, session in ipairs(sessions.sessions or {}) do
		if session.session_id ~= exclude_session_id then
			local full = json({ "session", "inspect", session.session_id, "--json" })
			local blocks = json({ "block", "ls", "-s", session.session_id, "--json" })
			if full and blocks then
				vim.list_extend(targets, inspect_blocks(blocks.blocks or {}, full, nil))
			end
		end
	end

	if #targets == 0 then
		return nil, "No AI agent pane found in Rex"
	end
	return targets
end

local function in_rex_terminal()
	local block = vim.env.REX_BLOCK
	local server = vim.env.REX_SERVER
	local bin_dir = vim.env.REX_BIN_DIR
	return (block and block ~= "") or (server and server ~= "") or (bin_dir and bin_dir ~= "")
end

function M.list()
	if not in_rex_terminal() then
		return nil, "Run inside a Rex terminal (REX_BLOCK/REX_SERVER is not set)"
	end

	local self_id = vim.env.REX_BLOCK
	local session
	if self_id and self_id ~= "" then
		-- A long-lived tmux server keeps the REX_BLOCK of the pane that started
		-- it, which may already be gone. Treat a failed lookup as stale and scan
		-- every session instead of refusing to work inside tmux.
		session = json({ "session", "inspect", self_id, "--json" })
	end

	if session then
		local blocks, block_err = json({ "block", "ls", "-s", session.session_id, "--json" })
		if not blocks then
			return nil, block_err
		end

		-- Match Herdr: list every agent, then let the chooser prefer the ones
		-- inside the current project. The current session is scanned first so
		-- its pane can carry the focus marker and self-exclusion.
		local targets = inspect_blocks(blocks.blocks or {}, session, self_id)
		local others, others_err = scan_sessions(session.session_id)
		if others then
			vim.list_extend(targets, others)
		end
		if #targets == 0 then
			return nil, others_err or "No AI agent pane found in Rex"
		end
		return targets
	end

	return scan_sessions(nil)
end

function M.signature(target)
	return {
		backend = "rex",
		block_id = target.id,
		session_id = target.session_id,
		agent = target.agent,
		cwd = target.cwd and common.normalize_path(target.cwd) or nil,
	}
end

local function same_signature(left, right)
	return type(left) == "table"
		and type(right) == "table"
		and left.backend == "rex"
		and right.backend == "rex"
		and left.block_id == right.block_id
		and left.session_id == right.session_id
		and left.agent == right.agent
end

function M.resolve(target)
	local info, err = json({ "block", "inspect", target.id, "--json" })
	if not info then
		return nil, err or "The selected Rex pane was not found"
	end

	local process, process_err = json({ "block", "call", "-b", target.id, "process" })
	if not process then
		return nil, process_err or "Unable to read the selected Rex pane"
	end

	local records = json({ "block", "call", "-b", target.id, "program_resume_records" })
	local title = json({ "block", "call", "-b", target.id, "title" })
	local key = program_key(process, records, title and title.title)
	if key ~= target.agent then
		return nil, "The selected Rex pane is running something else now"
	end

	return target
end

local function bracketed_paste(modes)
	for _, mode in ipairs((modes and modes.modes) or {}) do
		if mode.number == BRACKETED_PASTE then
			return mode.set == true
		end
	end
	return false
end

function M.send(target, text)
	local live, err = M.resolve(target)
	if not live then
		return false, err
	end

	text = text:gsub("\r\n", "\n"):gsub("\n+$", "")
	if text == "" then
		return false, "Nothing to send"
	end

	local modes = json({ "block", "call", "-b", target.id, "modes" })
	local paste = bracketed_paste(modes)
	local payload
	if paste then
		payload = PASTE_START .. text .. PASTE_END
	else
		payload = text:gsub("\n", " ")
	end

	local sent, send_err = start({ "send", "-b", target.id }, { stdin = payload })
	if not sent then
		return false, send_err
	end
	local sent_result = sent:wait()
	if sent_result.code ~= 0 then
		return false, command_error(sent_result, "rex send failed")
	end

	local entered, enter_err = start({ "send-key", "-b", target.id, "enter" })
	if not entered then
		return false, enter_err
	end
	local enter_result = entered:wait()
	if enter_result.code ~= 0 then
		return false, command_error(enter_result, "Failed to send Enter")
	end

	if not paste then
		return true, "Sent as one line because bracketed paste is disabled"
	end
	return true
end

function M.format(target, remembered)
	local marker = target.focused and "*" or " "
	if remembered and same_signature(M.signature(target), remembered) then
		marker = ">"
	end

	local context = {}
	if target.cwd and target.cwd ~= "" then
		context[#context + 1] = "path " .. (common.display_path(target.cwd) or target.cwd)
	end
	if target.session_label and target.session_label ~= "" then
		context[#context + 1] = "session " .. target.session_label
	end
	if target.title and vim.trim(target.title) ~= "" then
		context[#context + 1] = string.format('title "%s"', vim.trim(target.title))
	end
	if target.id then
		context[#context + 1] = target.id
	end

	local parts = { marker .. " " .. (target.name or target.agent or "AI agent") }
	if #context > 0 then
		parts[#parts + 1] = table.concat(context, " · ")
	end
	return table.concat(parts, " · ")
end

function M.choose(targets, file_key, file_label, root, callback)
	local remembered = common.selected[file_key]
	local matching = vim.tbl_filter(function(target)
		return common.path_is_within(target.cwd, root)
	end, targets)
	local candidates = #matching > 0 and matching or targets

	if #candidates == 0 then
		notify("No AI agent pane found in Rex", vim.log.levels.ERROR)
		return
	end

	table.sort(candidates, function(left, right)
		local left_remembered = remembered and same_signature(M.signature(left), remembered) or false
		local right_remembered = remembered and same_signature(M.signature(right), remembered) or false
		if left_remembered ~= right_remembered then
			return left_remembered
		end
		if (left.focused == true) ~= (right.focused == true) then
			return left.focused == true
		end
		if (left.session_label or "") ~= (right.session_label or "") then
			return (left.session_label or "") < (right.session_label or "")
		end
		if (left.name or "") ~= (right.name or "") then
			return (left.name or "") < (right.name or "")
		end
		return (left.id or "") < (right.id or "")
	end)

	common.select_destination(candidates, {
		prompt = string.format("Choose a Rex agent for %s:", file_label),
		format_item = function(target)
			return M.format(target, remembered)
		end,
		snacks_format_item = function(target)
			return M.format(target, remembered)
		end,
		snacks = {
			layout = {
				hidden = { "preview" },
				layout = {
					backdrop = false,
					width = 0.75,
					min_width = 80,
					max_width = 140,
					height = 0.4,
					min_height = 2,
					box = "vertical",
					border = true,
					title = "{title}",
					title_pos = "center",
					{ win = "input", height = 1, border = "bottom" },
					{ win = "list", border = "none" },
				},
			},
		},
	}, function(target)
		if target then
			common.selected[file_key] = M.signature(target)
			callback(target)
		end
	end)
end

function M.prompt_selection()
	local selection, err = common.visual_selection()
	if not selection then
		notify(err, vim.log.levels.WARN)
		return
	end

	local targets, list_err = M.list()
	if not targets then
		notify(list_err, vim.log.levels.ERROR)
		return
	end

	M.choose(targets, selection.cache_key, selection.display_path, selection.root, function(target)
		common.ask_question(target.name, target.id, function(question)
			if not question or vim.trim(question) == "" then
				return
			end

			local prompt = string.format("%s\n\nQuestion:\n%s", common.context_text(selection), question)
			local ok, message = M.send(target, prompt)
			if not ok then
				notify(message, vim.log.levels.ERROR)
				return
			end

			local success = string.format("Selection sent to %s (%s)", target.name, target.id)
			if message then
				success = success .. " · " .. message
			end
			notify(success, message and vim.log.levels.WARN or vim.log.levels.INFO)
		end)
	end)
end

function M.select_agent()
	local bufnr = vim.api.nvim_get_current_buf()
	local root = common.project_root(bufnr)
	local file_key, file_label = common.buffer_info(bufnr)
	local targets, err = M.list()
	if not targets then
		notify(err, vim.log.levels.ERROR)
		return
	end

	M.choose(targets, file_key, file_label, root, function(target)
		notify(string.format("Using %s (%s) for this file", target.name, target.id))
	end)
end

M._test = {
	AGENTS = AGENTS,
	bracketed_paste = bracketed_paste,
	choose = M.choose,
	format = M.format,
	inspect_blocks = inspect_blocks,
	list = M.list,
	program_key = program_key,
	reset = common.reset_selected,
	reset_bin = function()
		rex_path = nil
	end,
	resolve = M.resolve,
	rex_bin = rex_bin,
	send = M.send,
	signature = M.signature,
}

return M
