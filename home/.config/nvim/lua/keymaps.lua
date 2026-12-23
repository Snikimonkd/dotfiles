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

-- insert a lowercase UUID before the cursor
k.set("n", "<leader>uu", function()
	local result = vim.system({ "uuidgen" }, { text = true }):wait()
	if result.code ~= 0 then
		vim.notify(result.stderr, vim.log.levels.ERROR)
		return
	end
	vim.api.nvim_put({ vim.trim(result.stdout):lower() }, "c", false, false)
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
end)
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
k.set("n", "<leader>F", builtin.find_files)
-- find text in all files
k.set("n", "<leader>f", builtin.live_grep)
-- browse open buffers
k.set("n", "<leader>bf", builtin.buffers)
-- git status
k.set("n", "<leader>gs", builtin.git_status)

k.set("n", "<leader><leader>ll", "<cmd>source %<CR>")
k.set("n", "<leader>ll", ":.lua<CR>")
k.set("v", "<leader>ll", ":lua<CR>")

-- remove all default gr* maps, otherwise gr waits for timeoutlen
k.del("n", { "grr", "gri", "gra", "grn", "grt", "grx" })
-- lsp references
k.set("n", "gr", builtin.lsp_references)
-- lsp implementations
k.set("n", "gi", builtin.lsp_implementations)
-- git conflicts
k.set("n", "<leader>lc", ":Telescope conflicts<CR>")

-- go generate current file
k.set("n", "<leader>gg", function()
	vim.notify("Running go generate")
	vim.system(
		{ "go", "generate", vim.fn.expand("%:p") },
		{ text = true },
		vim.schedule_wrap(function(result)
			if result.code ~= 0 then
				local err = vim.trim(result.stderr)
				vim.notify(err ~= "" and err or "go generate exited with code " .. result.code, vim.log.levels.ERROR)
				return
			end
			vim.notify("✓ go generate completed")
		end)
	)
end)

-- add json tags
k.set("n", "<leader>at", ":GoTagAdd json<CR>")

-- open files redactor
k.set("n", "-", "<CMD>Oil --float<CR>")

-- replace word under cursor with clipboard in the whole buffer
k.set("n", "<leader>mp", ":%s/<C-R><C-W>/<C-R>*/g")
