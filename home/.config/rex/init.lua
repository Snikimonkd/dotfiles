require("shortcuts")

local terminal = "com.superlogical.terminal"
local shell = "com.superlogical.terminal.shell"
local nvim = "/opt/homebrew/bin/nvim"
local o3 = "/Users/slukash/.o3-cli/bin/o3"

local function run(argv, cwd)
	local result, err = rex.exec(argv, { cwd = cwd })
	if not result then
		error(err, 0)
	end
	if not result.ok then
		local message = result.stderr ~= "" and result.stderr or result.stdout
		error(message ~= "" and message or (argv[1] .. " failed"), 0)
	end
	return result.stdout
end

local function terminal_directory(ctx)
	local process, err = rex.block.call(terminal, "process", { block_id = ctx.block_id })
	if not process then
		error(err, 0)
	end
	return process.foreground and process.foreground.cwd
		or process.child and process.child.cwd
		or error("Could not determine the focused terminal's working directory.", 0)
end

local function repository_root(ctx)
	local cwd = terminal_directory(ctx)
	local root = run({ "git", "rev-parse", "--show-toplevel" }, cwd)
	return root:gsub("[\r\n]+$", "")
end

local function worktree_records(root)
	local output = run({ "git", "worktree", "list", "--porcelain" }, root)
	local records = {}
	local current

	for line in (output .. "\n"):gmatch("(.-)\n") do
		local path = line:match("^worktree (.+)$")
		if path then
			current = { path = path }
			table.insert(records, current)
		elseif current then
			local branch = line:match("^branch refs/heads/(.+)$")
			if branch then current.branch = branch end
			local head = line:match("^HEAD (.+)$")
			if head then current.head = head end
			if line == "bare" then current.bare = true end
		end
	end

	local base_checkout
	for _, record in ipairs(records) do
		if not record.bare then
			base_checkout = record.path
			break
		end
	end
	return records, base_checkout or root
end

local function session_for_label(label)
	local result, err = rex.call("session.list", {})
	if not result then error(err, 0) end
	for _, session in ipairs(result.sessions or {}) do
		if session.label == label then return session end
	end
end

local function select_session(session_id)
	rex.client.queue("session.select", { session_id = session_id })
end

local function worktree_session_label(record)
	local common_dir = run(
		{ "git", "rev-parse", "--path-format=absolute", "--git-common-dir" },
		record.path
	):gsub("[\r\n]+$", "")
	local repo_root = common_dir:gsub("/%.git$", "")
	local repo = repo_root:match("([^/]+)$")
	local branch = record.branch or record.path:match("([^/]+)$")
	return repo .. ": " .. branch
end

local function program_layout(path, label, command)
	return rex.layout.block({
		flavor = shell,
		label = label,
		options = { cwd = path, command = command },
	})
end

local function process_has_not_exited(session_id, block_id)
	local process, err = rex.call("com.superlogical.terminal.process", {
		session_id = session_id,
		block_id = block_id,
	})
	if not process then error(err, 0) end
	return process.last_exit == nil
end

local function failed_worktree_window(session_id, window, label)
	if window.label ~= label then return false end
	local terminal_count = 0
	for _, layer in ipairs(window.layers or {}) do
		for _, block in ipairs(layer.blocks or {}) do
			if block.creator_name == terminal then
				terminal_count = terminal_count + 1
				if process_has_not_exited(session_id, block.block_id) then return false end
			end
		end
	end
	return terminal_count > 0
end

local function open_worktree_session(record)
	local branch_label = record.branch or record.path:match("([^/]+)$")
	local label = worktree_session_label(record)
	local existing = session_for_label(label)
	if existing then
		local view, view_err = rex.call("session.view", { session_id = existing.session_id })
		if not view then error(view_err, 0) end
		local has_nvim_tab = false
		local has_o3_tab = false
		for _, window in ipairs(view.windows or {}) do
			if window.label == "nvim" or window.label == "o3 agent codex" then
				local running = false
				for _, layer in ipairs(window.layers or {}) do
					for _, block in ipairs(layer.blocks or {}) do
						if block.creator_name == terminal
							and process_has_not_exited(existing.session_id, block.block_id) then
							running = true
						end
					end
				end
				if running and window.label == "nvim" then has_nvim_tab = true end
				if running and window.label == "o3 agent codex" then has_o3_tab = true end
			end
		end
		for _, window in ipairs(view.windows or {}) do
			if failed_worktree_window(existing.session_id, window, branch_label) then
				rex.call("session.close_window", {
					session_id = existing.session_id,
					window_id = window.window_id,
				})
			end
		end
		if not has_nvim_tab then
			local _, window_err = rex.call("session.new_window", {
				session_id = existing.session_id,
				window_label = "nvim",
				layout = program_layout(record.path, "nvim", { nvim }),
			})
			if window_err then error(window_err, 0) end
		end
		if not has_o3_tab then
			local _, window_err = rex.call("session.new_window", {
				session_id = existing.session_id,
				window_label = "o3 agent codex",
				layout = program_layout(record.path, "o3 agent codex", { o3, "agent", "codex" }),
			})
			if window_err then error(window_err, 0) end
		end
		select_session(existing.session_id)
		return { session_id = existing.session_id, worktree = record.path }
	end

	local created, err = rex.call("session.create", {
		label = label,
		initial_windows = {
			{
				window_label = "nvim",
				layout = program_layout(record.path, "nvim", { nvim }),
			},
			{
				window_label = "o3 agent codex",
				layout = program_layout(record.path, "o3 agent codex", { o3, "agent", "codex" }),
			},
		},
	})
	if not created then error(err, 0) end
	select_session(created.session_id)
	return { session_id = created.session_id, worktree = record.path }
end

rex.action({
	name = "session_picker",
	title = "Sessions",
	description = "Switch to an open session or create a named session.",
	category = "Session",
	keywords = "active sessions create new name",
	run = function(ctx)
		local sessions, err = rex.call("session.list", {})
		if not sessions then error(err, 0) end

		local items = {}
		local process, process_err = rex.block.call(terminal, "process", { block_id = ctx.block_id })
		local cwd = process and (
			process.foreground and process.foreground.cwd
			or process.child and process.child.cwd
		)
		if not process and process_err then
			rex.log("debug", process_err)
		end

		for _, session in ipairs(sessions.sessions or {}) do
			table.insert(items, {
				id = session.session_id,
				title = session.label,
				icon = "terminal",
			})
		end

		local selected, pick_err = rex.ui.pick({
			title = "Sessions",
			placeholder = "Search sessions or enter a name",
			allow_other = true,
			items = items,
		})
		if not selected then return end
		if pick_err then error(pick_err, 0) end

		if type(selected) == "table" then
			local name = selected.text and selected.text:match("^%s*(.-)%s*$")
			if not name or name == "" then return end
			for _, session in ipairs(sessions.sessions or {}) do
				if session.label == name then
					select_session(session.session_id)
					return
				end
			end
			local options = {}
			if cwd then options.cwd = cwd end
			local created, create_err = rex.call("session.create", {
				label = name,
				initial_windows = {
					{
						window_label = "Terminal",
						layout = rex.layout.block({
							flavor = shell,
							label = "shell",
							options = options,
						}),
					},
				},
			})
			if not created then error(create_err, 0) end
			select_session(created.session_id)
			return created
		end
		select_session(selected)
	end,
})

rex.action({
	name = "repository_worktree_picker",
	title = "Git: Open Worktree…",
	description = "Open a worktree in its session or create that session.",
	category = "Git",
	keywords = "branch session project",
	run = function(ctx)
		local root = repository_root(ctx)
		local records, base_checkout = worktree_records(root)
		local items = {}
		for _, record in ipairs(records) do
			if not record.bare and record.path ~= base_checkout then
				local label = record.branch or record.path:match("([^/]+)$")
				table.insert(items, {
					id = record.path,
					title = label,
					subtitle = record.path,
					icon = "branch",
				})
			end
		end

		local selected, pick_err = rex.ui.pick({
			title = "Repository Worktrees",
			placeholder = "Filter worktrees",
			items = items,
		})
		if not selected then return end
		if pick_err then error(pick_err, 0) end

		for _, record in ipairs(records) do
			if record.path == selected then return open_worktree_session(record) end
		end
	end,
})
