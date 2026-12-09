local M = {}

M.agent_names = {
	claude = "Claude Code",
	codex = "Codex",
	opencode = "OpenCode",
	omp = "OMP",
	gemini = "Gemini CLI",
	aider = "Aider",
	["cursor-agent"] = "Cursor Agent",
	pi = "Pi",
}

M.worker_token = "agent_layout_worker"

-- Signatures selected for a file, shared by every backend. A signature from
-- another backend simply never matches, so switching backends cannot send to
-- the wrong pane.
M.selected = {}

function M.notify(title, message, level)
	vim.notify(message, level or vim.log.levels.INFO, { title = title })
end

function M.reset_selected()
	for key in pairs(M.selected) do
		M.selected[key] = nil
	end
end

function M.normalize_path(path)
	if not path or path == "" then
		return nil
	end
	return vim.uv.fs_realpath(path) or vim.fs.normalize(path)
end

function M.display_path(path)
	if not path or path == "" then
		return nil
	end
	return vim.fn.fnamemodify(path, ":~:.")
end

function M.path_is_within(path, root)
	path = M.normalize_path(path)
	root = M.normalize_path(root)
	if not path or not root then
		return false
	end
	return path == root or vim.startswith(path, root .. "/")
end

function M.project_root(bufnr)
	local root = vim.fs.root(bufnr, ".git")
	return M.normalize_path(root or vim.fn.getcwd())
end

function M.buffer_info(bufnr)
	local path = vim.api.nvim_buf_get_name(bufnr)
	if path == "" then
		return string.format("buf:%d", bufnr), "[No Name]"
	end

	local root = M.project_root(bufnr)
	local absolute = M.normalize_path(path) or path
	local display = (root and absolute and M.path_is_within(absolute, root) and vim.fs.relpath(root, absolute))
		or vim.fn.fnamemodify(path, ":~:.")
	return absolute, display
end

function M.visual_selection()
	local bufnr = vim.api.nvim_get_current_buf()
	local mode = vim.fn.mode()
	local start_pos = vim.fn.getpos("v")
	local end_pos = vim.fn.getpos(".")

	if mode ~= "v" and mode ~= "V" and mode ~= "\22" then
		start_pos = vim.fn.getpos("'<")
		end_pos = vim.fn.getpos("'>")
		mode = vim.fn.visualmode()
	end

	local start_line, start_col = start_pos[2], start_pos[3]
	local end_line, end_col = end_pos[2], end_pos[3]
	if start_line == 0 or end_line == 0 then
		return nil, "No visual selection found"
	end

	if start_line > end_line or (start_line == end_line and start_col > end_col) then
		start_line, end_line = end_line, start_line
		start_col, end_col = end_col, start_col
	end
	if mode == "\22" and start_col > end_col then
		start_col, end_col = end_col, start_col
	end

	local lines = vim.api.nvim_buf_get_lines(bufnr, start_line - 1, end_line, false)
	if mode == "\22" then
		for index, line in ipairs(lines) do
			lines[index] = line:sub(start_col, end_col)
		end
	elseif mode ~= "V" then
		if #lines == 1 then
			lines[1] = lines[1]:sub(start_col, end_col)
		else
			lines[1] = lines[1]:sub(start_col)
			lines[#lines] = lines[#lines]:sub(1, end_col)
		end
	end

	local cache_key, display = M.buffer_info(bufnr)
	return {
		cache_key = cache_key,
		display_path = display,
		filetype = vim.bo[bufnr].filetype,
		lines = lines,
		root = M.project_root(bufnr),
		start_line = start_line,
		end_line = end_line,
	}
end

local function code_fence(lines)
	local longest = 0
	for _, line in ipairs(lines) do
		for run in line:gmatch("`+") do
			longest = math.max(longest, #run)
		end
	end
	return string.rep("`", math.max(4, longest + 1))
end

function M.context_text(selection)
	local fence = code_fence(selection.lines)
	return string.format(
		"Selection from @%s (lines %d-%d):\n\n%s%s\n%s\n%s",
		selection.display_path,
		selection.start_line,
		selection.end_line,
		fence,
		selection.filetype,
		table.concat(selection.lines, "\n"),
		fence
	)
end

function M.select_destination(items, opts, on_choice)
	local ok, snacks = pcall(require, "snacks")
	if ok and snacks.picker and type(snacks.picker.select) == "function" then
		local snacks_opts = vim.tbl_extend("force", {}, opts)
		snacks_opts.format_item = opts.snacks_format_item or opts.format_item
		snacks_opts.snacks_format_item = nil
		snacks.picker.select(items, snacks_opts, on_choice)
		return
	end

	local fallback_opts = vim.tbl_extend("force", {}, opts)
	fallback_opts.snacks = nil
	fallback_opts.snacks_format_item = nil
	vim.ui.select(items, fallback_opts, on_choice)
end

local function insert_newline(win)
	local row, column = unpack(vim.api.nvim_win_get_cursor(win.win))
	vim.api.nvim_buf_set_text(win.buf, row - 1, column, row - 1, column, { "", "" })
	vim.api.nvim_win_set_cursor(win.win, { row + 1, 0 })
end

local function delete_before_cursor(win)
	local row, column = unpack(vim.api.nvim_win_get_cursor(win.win))
	local line = vim.api.nvim_buf_get_lines(win.buf, row - 1, row, false)[1]
	if column > 0 then
		local positions = vim.str_utf_pos(line:sub(1, column))
		local previous_column = positions[#positions] - 1
		vim.api.nvim_buf_set_text(win.buf, row - 1, previous_column, row - 1, column, {})
		vim.api.nvim_win_set_cursor(win.win, { row, previous_column })
		return
	end
	if row == 1 then
		return
	end

	local previous = vim.api.nvim_buf_get_lines(win.buf, row - 2, row - 1, false)[1]
	vim.api.nvim_buf_set_text(win.buf, row - 2, #previous, row - 1, 0, {})
	vim.api.nvim_win_set_cursor(win.win, { row - 1, #previous })
end

function M.ask_question(name, location, callback)
	local opts = {
		prompt = string.format(
			"Ask %s · %s  (Enter send · S-Enter/C-J newline)",
			name,
			location
		),
		expand = false,
		win = {
			height = 7,
			width = 80,
			actions = {
				delete_before_cursor = delete_before_cursor,
				insert_newline = insert_newline,
			},
			keys = {
				i_bs = { "<bs>", "delete_before_cursor", mode = "i" },
				i_ctrl_j = { "<c-j>", "insert_newline", mode = "i" },
				i_down = false,
				i_s_cr = { "<s-cr>", "insert_newline", mode = "i" },
				i_up = false,
			},
		},
	}
	local ok, snacks = pcall(require, "snacks")
	if ok then
		snacks.input(opts, callback)
		return
	end

	vim.ui.input({ prompt = opts.prompt }, callback)
end

return M
