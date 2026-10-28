local k = vim.keymap

-- open file tree
k.set("n", "<leader>t", ":NvimTreeToggle<CR>")
-- open file tree on current file
k.set("n", "<leader>T", ":NvimTreeFindFile<CR>")

-- close buffer wihtout closing of the window
k.set("n", "<leader>x", ":bp<bar>sp<bar>bn<bar>bd<CR>")
-- prev buffer
k.set("n", "<S-Tab>", ":bprev<CR>")
-- next buffer
k.set("n", "<Tab>", ":bnext<CR>")

-- redo
k.set("n", "<S-u>", "<C-r>")

-- Clear search highlighting with esc
k.set("n", "<Esc>", ":noh <CR>")

-- generate unit test
k.set("n", "<leader>ut", ":GoTestAdd<CR>")

-- run test case under cursor (table case name / t.Run) in a split, see lua/plugins/go_test/runner.lua
k.set("n", "<leader>gt", function()
	require("plugins.go_test.runner").run_nearest()
end)
-- run nearest test with vim-test
k.set("n", "<leader>gT", ":TestNearest -strategy=neovim -count=1<CR>")

-- generate uuid and past undder the cursor (very usefull in tests)
k.set("n", "<leader>uu", function()
	local pos = vim.api.nvim_win_get_cursor(0)

	local command = "uuidgen | tr '[:upper:]' '[:lower:]'"

	io.stdout:setvbuf("no")
	local handle = io.popen(command, "r")
	local result = ""
	if handle then
		handle:flush()
		result = handle:read("*all")
		handle:close()
		result = string.gsub(result, "\r", "")
		result = string.gsub(result, "\n", "")
		vim.api.nvim_buf_set_text(0, pos[1] - 1, pos[2], pos[1] - 1, pos[2], { result })
	else
		vim.print("something went wrong with uuidgen")
	end
end)

k.set("n", "<leader>c", ":hor below Rest run<cr>")
k.set("n", "<leader>pp", ":hor below Rest open<cr>")

-- vertical split
k.set("n", "<leader>v", ":vsplit<CR>")

-- Copy relative path with the cursor line: path/to/file.go:59
vim.api.nvim_create_user_command("CRpath", function()
	local path = vim.fn.expand("%:p:.") .. ":" .. vim.fn.line(".")
	vim.fn.setreg("+", path)
	vim.notify(path)
end, {})
k.set("n", "<leader>rp", ":CRpath<CR>")

-- znemode
k.set("n", "<leader>zm", ":Zenmode 30<CR>")

local builtin = require("telescope.builtin")
-- diagnostics: errors, warnings, info, hints; inside a severity the current buffer first.
-- builtin.diagnostics can't do it: its sort_by = "severity" compares severity names
-- as strings (ERROR < HINT < INFO < WARN)
k.set("n", "<leader>dd", function()
	local cur = vim.api.nvim_get_current_buf()
	-- same item shape as builtin.diagnostics, plus numeric severity for sorting
	local items = {}
	for _, d in ipairs(vim.diagnostic.get()) do
		table.insert(items, {
			bufnr = d.bufnr,
			filename = vim.api.nvim_buf_get_name(d.bufnr),
			lnum = d.lnum + 1,
			col = d.col + 1,
			text = vim.trim((d.message:gsub("\n", ""))),
			code = d.code,
			type = vim.diagnostic.severity[d.severity],
			severity = d.severity,
		})
	end
	if #items == 0 then
		vim.notify("No diagnostics found")
		return
	end
	table.sort(items, function(a, b)
		if a.severity ~= b.severity then
			return a.severity < b.severity
		end
		if a.bufnr ~= b.bufnr then
			if a.bufnr == cur or b.bufnr == cur then
				return a.bufnr == cur
			end
			return a.bufnr < b.bufnr
		end
		return a.lnum < b.lnum
	end)

	local conf = require("telescope.config").values
	require("telescope.pickers")
		.new({}, {
			prompt_title = "Workspace Diagnostics",
			finder = require("telescope.finders").new_table({
				results = items,
				entry_maker = require("telescope.make_entry").gen_from_diagnostics({}),
			}),
			previewer = conf.qflist_previewer({}),
			sorter = conf.prefilter_sorter({ tag = "type", sorter = conf.generic_sorter({}) }),
		})
		:find()
end)
-- find file
k.set("n", "<leader>F", builtin.find_files, {})
-- find text in all files
k.set("n", "<leader>f", builtin.live_grep, {})
-- browse open buffers
k.set("n", "<leader>bf", builtin.buffers, {})
-- git status
k.set("n", "<leader>gs", builtin.git_status, {})

k.set("n", "<leader><leader>ll", "<cmd>source %<CR>")
k.set("n", "<leader>ll", ":.lua<CR>")
k.set("v", "<leader>ll", ":lua<CR>")

-- remove all default gr* maps, otherwise gr waits for timeoutlen
vim.keymap.del("n", "grr")
vim.keymap.del("n", "gri")
vim.keymap.del("n", "gra")
vim.keymap.del("n", "grn")
vim.keymap.del("n", "grt")
vim.keymap.del("n", "grx")
-- lsp references
k.set("n", "gr", builtin.lsp_references, {})
-- lsp implementations
k.set("n", "gi", builtin.lsp_implementations, {})
-- git conflicts
k.set("n", "<leader>lc", ":Telescope conflicts<CR>", {})

-- go generate current file
k.set("n", "<leader>gg", function()
	local path = vim.fn.expand("%:p")
	vim.notify("running go generate", vim.log.levels.INFO)

	vim.fn.jobstart({ "go", "generate", path }, {
		on_exit = function(_, exit_code, _)
			if exit_code == 0 then
				vim.notify("✓  go generate completed", vim.log.levels.INFO)
			end
		end,
		on_stderr = function(_, data, _)
			if data and #data > 0 and data[1] ~= "" then
				vim.notify_once("Error: " .. table.concat(data, "\n"), vim.log.levels.ERROR)
			end
		end,
	})
end, {})

-- add json tags
k.set("n", "<leader>at", ":GoTagAdd json<CR>")

-- open files redactor
k.set("n", "-", "<CMD>Oil --float<CR>")

-- tmux navigator does the same
-- k.set("n", "<c-h>", "<C-w>h")
-- k.set("n", "<c-j>", "<C-w>j")
-- k.set("n", "<c-k>", "<C-w>k")
-- k.set("n", "<c-l>", "<C-w>l")

-- replace word under cursor with clipboard in the whole buffer
k.set("n", "<leader>mp", ":%s/<C-R><C-W>/<C-R>*/g")
