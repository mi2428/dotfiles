local M = {}

local catppuccin = require("config.catppuccin")

local entry_delimiter = "\t"
local commands_registered = false
local added_file_sign_ns = vim.api.nvim_create_namespace("dotfiles-review-added-file")
local ansi_reset = "\27[0m"
local palette = catppuccin.palette()

local function hex_to_ansi(hex)
	local sanitized = hex:gsub("#", "")
	local r = tonumber(sanitized:sub(1, 2), 16)
	local g = tonumber(sanitized:sub(3, 4), 16)
	local b = tonumber(sanitized:sub(5, 6), 16)
	return string.format("\27[38;2;%d;%d;%dm", r, g, b)
end

local ansi = {
	green = hex_to_ansi(palette.green),
	red = hex_to_ansi(palette.red),
	yellow = hex_to_ansi(palette.yellow),
	blue = hex_to_ansi(palette.blue),
	muted = hex_to_ansi(palette.overlay1),
}

local function colorize(text, color)
	return color .. text .. ansi_reset
end

local function status_color(status)
	if status == "A" then
		return ansi.green
	end
	if status == "D" then
		return ansi.red
	end
	if status == "R" then
		return ansi.yellow
	end
	if status == "C" then
		return ansi.blue
	end
	return ansi.muted
end

local function format_count(prefix, value, color)
	return colorize(string.format("%s%-4s", prefix, value), color)
end

local function git(args, cwd)
	local result = vim.system(vim.list_extend({ "git" }, args), { cwd = cwd, text = true }):wait()
	if result.code ~= 0 then
		return nil, vim.trim(result.stderr or result.stdout or "")
	end

	return vim.trim(result.stdout or ""), nil
end

local function resolve_state()
	-- Review sessions are driven by environment variables so external tools can
	-- open Neovim directly inside a PR/worktree context without extra prompts.
	local env = vim.env
	if not env.NVIM_REVIEW_MODE or env.NVIM_REVIEW_MODE == "" or env.NVIM_REVIEW_MODE == "0" then
		return nil
	end

	local base = env.NVIM_REVIEW_BASE
	local head = env.NVIM_REVIEW_HEAD
	if not base or base == "" or not head or head == "" then
		vim.notify("Review mode requires NVIM_REVIEW_BASE and NVIM_REVIEW_HEAD", vim.log.levels.ERROR)
		return nil
	end

	local worktree = env.NVIM_REVIEW_WORKTREE
	if not worktree or worktree == "" then
		worktree = git({ "rev-parse", "--show-toplevel" }, vim.fn.getcwd())
	end
	if not worktree or worktree == "" then
		vim.notify("Review mode requires a Git worktree", vim.log.levels.ERROR)
		return nil
	end

	local merge_base, err = git({ "merge-base", base, head }, worktree)
	if not merge_base or merge_base == "" then
		vim.notify(("Unable to compute review merge-base: %s"):format(err or "unknown error"), vim.log.levels.ERROR)
		return nil
	end

	return {
		base = base,
		head = head,
		pr = env.NVIM_REVIEW_PR ~= "" and env.NVIM_REVIEW_PR or nil,
		range = ("%s...%s"):format(base, head),
		repo_root = env.NVIM_REVIEW_REPO_ROOT ~= "" and env.NVIM_REVIEW_REPO_ROOT or worktree,
		worktree = worktree,
		merge_base = merge_base,
	}
end

M.state = resolve_state()

function M.gitsigns_base()
	return M.state and M.state.merge_base or nil
end

local function mark_added_file(bufnr)
	if not M.state or not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].buftype ~= "" then
		return
	end

	vim.api.nvim_buf_clear_namespace(bufnr, added_file_sign_ns, 0, -1)
	if vim.api.nvim_buf_line_count(bufnr) == 0 then
		return
	end

	local file = vim.api.nvim_buf_get_name(bufnr)
	local prefix = M.state.worktree .. "/"
	if not vim.startswith(file, prefix) then
		return
	end

	local path = file:sub(#prefix + 1)
	local _, err = git({ "cat-file", "-e", M.state.merge_base .. ":" .. path }, M.state.worktree)
	if not err then
		return
	end

	-- Gitsigns cannot attach when the file has no blob in its custom base.
	-- A newly added review file differs on every line, so mirror its add sign
	-- across the complete buffer.
	for line = 0, vim.api.nvim_buf_line_count(bufnr) - 1 do
		vim.api.nvim_buf_set_extmark(bufnr, added_file_sign_ns, line, 0, {
			sign_text = "▎",
			sign_hl_group = "GitSignsAdd",
			priority = 20,
		})
	end
end

local function parse_numstat(review)
	local raw, err = git({ "diff", "--numstat", "--find-renames", review.range }, review.worktree)
	if not raw then
		vim.notify(("Unable to collect review diff stats: %s"):format(err or "unknown error"), vim.log.levels.ERROR)
		return {}
	end

	local stats = {}
	for line in raw:gmatch("[^\n]+") do
		local parts = vim.split(line, "\t", { plain = true, trimempty = false })
		local added = parts[1]
		local removed = parts[2]
		local path = parts[#parts]
		if path and path ~= "" then
			stats[path] = {
				added = added == "-" and "?" or added,
				removed = removed == "-" and "?" or removed,
			}
		end
	end

	return stats
end

local function collect_items(review)
	local raw, err = git({ "diff", "--name-status", "--find-renames", review.range }, review.worktree)
	if not raw then
		vim.notify(("Unable to collect review files: %s"):format(err or "unknown error"), vim.log.levels.ERROR)
		return {}
	end

	local stats = parse_numstat(review)
	local items = {}
	for line in raw:gmatch("[^\n]+") do
		local parts = vim.split(line, "\t", { plain = true, trimempty = false })
		local status_field = parts[1]
		local status = status_field and status_field:sub(1, 1) or nil
		local old_path = nil
		local path = nil

		if status == "R" or status == "C" then
			old_path = parts[2]
			path = parts[3]
		else
			path = parts[2]
		end

		if status and path and path ~= "" then
			local stat = stats[path] or { added = "?", removed = "?" }
			local display_path = old_path and ("%s -> %s"):format(old_path, path) or path
			items[#items + 1] = {
				status = status,
				path = path,
				old_path = old_path,
				added = stat.added,
				removed = stat.removed,
				display = table.concat({
					colorize(string.format("%-2s", status), status_color(status)),
					"  ",
					format_count("+", stat.added, ansi.green),
					" ",
					format_count("-", stat.removed, ansi.red),
					" ",
					display_path,
				}),
			}
		end
	end

	return items
end

local function entries_for(review)
	local entries = {}
	for _, item in ipairs(collect_items(review)) do
		entries[#entries + 1] = table.concat({
			item.display,
			item.path,
			item.old_path or "",
		}, entry_delimiter)
	end

	return entries
end

function M.entries()
	if not M.state then
		return {}
	end

	return entries_for(M.state)
end

local function parse_entry(line)
	local parts = vim.split(line or "", entry_delimiter, { plain = true, trimempty = false })
	local path = parts[2]
	if not path or path == "" then
		return nil
	end

	return {
		path = path,
		old_path = parts[3] ~= "" and parts[3] or nil,
	}
end

local function preview_command(review)
	return [=[bash -c '
line=$1
range=$2
IFS=$'\''\t'\'' read -r _ path old_path <<< "$line"
if [[ -z "$path" ]]; then
  exit 0
fi
args=("$path")
if [[ -n "$old_path" ]]; then
  args=("$old_path" "$path")
fi
delta_bin=$(command -v delta 2>/dev/null || true)
if [[ -z "$delta_bin" && -x /opt/homebrew/bin/delta ]]; then
  delta_bin=/opt/homebrew/bin/delta
fi
if [[ -n "$delta_bin" ]]; then
  preview_width=${FZF_PREVIEW_COLUMNS:-80}
  git diff --color=always "$range" -- "${args[@]}" \
    | "$delta_bin" --paging=never --width="$preview_width" \
      --file-style=omit --hunk-header-style=omit
else
  git diff --color=always "$range" -- "${args[@]}"
fi
' bash {} ]=] .. vim.fn.shellescape(review.range)
end

local function edit_file(review, path, vertical)
	local absolute = vim.fs.joinpath(review.worktree, path)
	if not vim.uv.fs_stat(absolute) then
		vim.notify(("File is not present in HEAD: %s"):format(path), vim.log.levels.WARN)
		return
	end
	vim.cmd((vertical and "vsplit " or "edit ") .. vim.fn.fnameescape(absolute))
end

local function open_picker(review, split)
	local entries = entries_for(review)
	if #entries == 0 then
		vim.notify("No files in the current diff", vim.log.levels.INFO)
		return
	end

	local prompt = review.prompt or (review.pr and ("PR " .. review.pr .. " review> ") or "review> ")

	require("fzf-lua").fzf_exec(entries, {
		cwd = review.worktree,
		headers = false,
		prompt = prompt,
		fzf_opts = {
			["--ansi"] = true,
			["--delimiter"] = entry_delimiter,
			["--with-nth"] = "1",
		},
		preview = preview_command(review),
		actions = {
			["default"] = function(selected)
				local entry = parse_entry(selected and selected[1])
				if entry then
					edit_file(review, entry.path, split == true)
				end
			end,
			["ctrl-v"] = function(selected)
				local entry = parse_entry(selected and selected[1])
				if entry then
					edit_file(review, entry.path, true)
				end
			end,
		},
	})
end

function M.open(split)
	if not M.state then
		vim.notify("Review mode is not active", vim.log.levels.WARN)
		return
	end

	open_picker(M.state, split)
end

function M.open_branch(split)
	local worktree, worktree_error = git({ "rev-parse", "--show-toplevel" }, vim.fn.getcwd())
	if not worktree or worktree == "" then
		vim.notify(
			("Branch diff requires a Git worktree: %s"):format(worktree_error or "unknown error"),
			vim.log.levels.WARN
		)
		return
	end

	local merge_base, merge_error = require("config.git_diff_context").branch_merge_base(0)
	if not merge_base then
		vim.notify(
			("Unable to compute the branch merge-base: %s"):format(merge_error or "unknown error"),
			vim.log.levels.WARN
		)
		return
	end

	open_picker({
		worktree = worktree,
		merge_base = merge_base,
		range = ("%s..HEAD"):format(merge_base),
		prompt = "branch> ",
	}, split)
end

local function collect_explorer_statuses(cwd)
	local raw, err =
		git({ "diff", "--name-status", "-z", "--find-renames", M.state.merge_base, "--" }, M.state.worktree)
	if not raw then
		vim.notify(("Unable to collect review file statuses: %s"):format(err or "unknown error"), vim.log.levels.ERROR)
		return {}
	end

	local statuses = {}
	local fields = vim.split(raw, "\0", { plain = true, trimempty = true })
	local index = 1
	while index <= #fields do
		local status = fields[index]:sub(1, 1)
		index = index + 1
		local path
		if status == "R" or status == "C" then
			index = index + 1
			path = fields[index]
			index = index + 1
		else
			path = fields[index]
			index = index + 1
		end

		if path and path ~= "" then
			statuses[#statuses + 1] = {
				file = vim.fs.joinpath(M.state.worktree, path),
				status = " " .. status,
			}
		end
	end

	local untracked = git({ "ls-files", "--others", "--exclude-standard", "-z" }, M.state.worktree)
	if untracked and untracked ~= "" then
		for _, path in ipairs(vim.split(untracked, "\0", { plain = true, trimempty = true })) do
			statuses[#statuses + 1] = {
				file = vim.fs.joinpath(M.state.worktree, path),
				status = " A",
			}
		end
	end

	local normalized_cwd = vim.fs.normalize(cwd)
	local prefix = normalized_cwd .. "/"
	return vim.tbl_filter(function(item)
		local file = vim.fs.normalize(item.file)
		return file == normalized_cwd or vim.startswith(file, prefix)
	end, statuses)
end

local function open_review_explorer()
	local explorer_git = require("snacks.explorer.git")
	if not explorer_git.dotfiles_review_update then
		local native_update = explorer_git.update
		explorer_git.dotfiles_review_update = native_update
		explorer_git.update = function(cwd, opts)
			local normalized_cwd = vim.fs.normalize(cwd)
			local worktree = vim.fs.normalize(M.state.worktree)
			if normalized_cwd ~= worktree and not vim.startswith(normalized_cwd, worktree .. "/") then
				return native_update(cwd, opts)
			end

			local changed = explorer_git._update(normalized_cwd, collect_explorer_statuses(normalized_cwd))
			if changed and opts and opts.on_update then
				vim.schedule(opts.on_update)
			end
		end
	end

	local editor_win = vim.api.nvim_get_current_win()
	require("snacks").explorer({
		cwd = M.state.worktree,
		focus = false,
		on_show = function()
			if vim.api.nvim_win_is_valid(editor_win) then
				vim.api.nvim_set_current_win(editor_win)
			end
		end,
	})
	require("config.sidebar").open_aerial({ source_win = editor_win })
end

local arglist_loading = false

function M.load_arglist_async()
	if arglist_loading then
		return
	end
	arglist_loading = true

	local paths = vim.fn.argv()
	local index = 1
	local function load_next()
		while index <= #paths do
			local path = paths[index]
			index = index + 1
			local buf = vim.fn.bufadd(path)
			if not vim.api.nvim_buf_is_loaded(buf) then
				vim.fn.bufload(buf)
				break
			end
		end

		if index <= #paths then
			vim.defer_fn(load_next, 10)
		else
			arglist_loading = false
		end
	end

	-- Let the initial editor, Trouble, and review Explorer render before loading
	-- the remaining files and starting their language servers one at a time.
	vim.defer_fn(load_next, 50)
end

function M.setup()
	if commands_registered then
		return
	end
	commands_registered = true

	vim.api.nvim_create_user_command("ReviewFiles", function()
		M.open(false)
	end, { desc = "Pick files in the review diff" })
	vim.api.nvim_create_user_command("ReviewFilesVsplit", function()
		M.open(true)
	end, { desc = "Pick review diff file in a vertical split" })

	if M.state then
		vim.keymap.set("n", "<leader>gr", function()
			M.open(false)
		end, { desc = "Review diff files" })
		local group = vim.api.nvim_create_augroup("dotfiles-review-added-file-sign", { clear = true })
		vim.api.nvim_create_autocmd("BufEnter", {
			group = group,
			callback = function(args)
				mark_added_file(args.buf)
			end,
		})
		vim.api.nvim_create_autocmd("VimEnter", {
			group = group,
			callback = function()
				for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
					mark_added_file(bufnr)
				end
				vim.schedule(open_review_explorer)
			end,
		})
		for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
			mark_added_file(bufnr)
		end
	end
end

return M
