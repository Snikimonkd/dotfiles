-- Run the go test under the cursor and stream its output into a split.
-- With treesitter it finds the table case (`name: "..."` in a slice literal) and
-- t.Run("...") subtests around the cursor; if there are none, the whole test runs.
-- The output is go test -json regrouped: each test result with its log below it.
local M = {}

-- field with the case name in table tests
local CASE_KEY = "name"
-- height of the output split
local HEIGHT = 12

local out = { buf = nil, job = nil }

local function text(node, bufnr)
	return vim.treesitter.get_node_text(node, bufnr)
end

-- value of a go string literal node, nil for anything else (e.g. tt.name)
local function string_value(node, bufnr)
	local t = node:type()
	if t == "raw_string_literal" then
		return text(node, bufnr):sub(2, -2)
	elseif t == "interpreted_string_literal" then
		-- enough for test names: only \" and \\ are unescaped
		return (text(node, bufnr):sub(2, -2):gsub('\\(["\\])', "%1"))
	end
end

-- { name: "...", ... } that is an element of a slice/array literal
local function table_case_name(node, bufnr)
	if node:type() ~= "literal_value" then
		return
	end
	local elem = node:parent()
	local list = elem and elem:parent()
	local comp = list and list:parent()
	if
		not (elem and elem:type() == "literal_element")
		or not (list and list:type() == "literal_value")
		or not (comp and comp:type() == "composite_literal")
	then
		return
	end
	local typ = comp:field("type")[1]
	if not typ or not vim.list_contains({ "slice_type", "array_type", "implicit_length_array_type" }, typ:type()) then
		return
	end
	for kv in node:iter_children() do
		if kv:type() == "keyed_element" then
			local key, value = kv:field("key")[1], kv:field("value")[1]
			if key and value and text(key, bufnr) == CASE_KEY then
				local lit = value:named_child(0)
				return lit and string_value(lit, bufnr)
			end
		end
	end
end

-- t.Run("...", ...) with a string literal as the name
local function t_run_name(node, bufnr)
	if node:type() ~= "call_expression" then
		return
	end
	local fn = node:field("function")[1]
	local field = fn and fn:type() == "selector_expression" and fn:field("field")[1]
	if not field or text(field, bufnr) ~= "Run" then
		return
	end
	local args = node:field("arguments")[1]
	local first = args and args:named_child(0)
	return first and string_value(first, bufnr)
end

-- test function name and subtest names (outer to inner) around the cursor
local function nearest(bufnr)
	local ok, parser = pcall(vim.treesitter.get_parser, bufnr, "go")
	if not ok or not parser then
		return
	end
	parser:parse()
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	local node = vim.treesitter.get_node({ bufnr = bufnr, pos = { row - 1, col } })
	local subtests = {}
	while node do
		if node:type() == "function_declaration" then
			local name = node:field("name")[1]
			local fname = name and text(name, bufnr)
			if fname and fname:match("^Test") then
				return fname, subtests
			end
			return
		end
		local sub = table_case_name(node, bufnr) or t_run_name(node, bufnr)
		if sub then
			table.insert(subtests, 1, sub)
		end
		node = node:parent()
	end
end

-- go test renames subtests: whitespace becomes "_" (rewrite in testing/match.go).
-- Map such names back to how they are written in the file: go name -> file name.
-- Names that two different file names turn into ("a b" and "a_b") stay as go prints them.
local function file_names(bufnr)
	local map, ambiguous = {}, {}
	local function visit(node)
		local name = table_case_name(node, bufnr) or t_run_name(node, bufnr)
		if name then
			local go_name = name:gsub("%s", "_")
			if map[go_name] and map[go_name] ~= name then
				ambiguous[go_name] = true
			end
			map[go_name] = name
		end
		for child in node:iter_children() do
			visit(child)
		end
	end
	visit(vim.treesitter.get_parser(bufnr, "go"):parse()[1]:root())
	for go_name, name in pairs(map) do
		if ambiguous[go_name] or go_name == name then
			map[go_name] = nil
		end
	end
	return map
end

-- full go test name with subtest names from the file; "#01" of duplicate names is kept
local function display_name(test, names)
	local parts = vim.split(test, "/", { plain = true })
	for i = 2, #parts do
		local base, dup = parts[i]:match("^(.-)(#%d+)$")
		base = base or parts[i]
		parts[i] = (names[base] or base) .. (dup or "")
	end
	return table.concat(parts, "/")
end

-- -run pattern: every level anchored, regexp metacharacters escaped;
-- spaces stay as is, go test turns them into "_" like in subtest names
local function run_pattern(test, subtests)
	local function quote(s)
		return "^" .. s:gsub("[%^%$%.%*%+%?%(%)%[%]%{%}%|\\]", "\\%0") .. "$"
	end
	local parts = { quote(test) }
	for _, s in ipairs(subtests) do
		parts[#parts + 1] = quote(s)
	end
	return table.concat(parts, "/")
end

-- output buffer, reused between runs, shown in a bottom split
local function output_win()
	if not (out.buf and vim.api.nvim_buf_is_valid(out.buf)) then
		out.buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_buf_set_name(out.buf, "gotest://output")
		vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = out.buf })
		vim.api.nvim_buf_call(out.buf, function()
			-- only the words, not whole lines
			vim.cmd([[
				syntax match GoTestFail /\<FAIL\>/
				syntax match GoTestPass /\<PASS\>/
				highlight default link GoTestFail DiagnosticError
				highlight default link GoTestPass DiagnosticOk
			]])
		end)
	end
	local win = vim.fn.bufwinid(out.buf)
	if win == -1 then
		local cur = vim.api.nvim_get_current_win()
		vim.cmd("botright " .. HEIGHT .. "split")
		win = vim.api.nvim_get_current_win()
		vim.api.nvim_win_set_buf(win, out.buf)
		vim.api.nvim_set_current_win(cur)
	end
	return win
end

-- out.fresh: the buffer was just cleared, the first write replaces its single empty line
local function write(lines)
	if not vim.api.nvim_buf_is_valid(out.buf) then
		return
	end
	vim.bo[out.buf].modifiable = true
	if out.fresh then
		vim.api.nvim_buf_set_lines(out.buf, 0, -1, false, lines)
		out.fresh = false
	else
		vim.api.nvim_buf_set_lines(out.buf, -1, -1, false, lines)
	end
	vim.bo[out.buf].modifiable = false
	-- follow the output
	local win = vim.fn.bufwinid(out.buf)
	if win ~= -1 then
		vim.api.nvim_win_set_cursor(win, { vim.api.nvim_buf_line_count(out.buf), 0 })
	end
end

local function clear()
	vim.bo[out.buf].modifiable = true
	vim.api.nvim_buf_set_lines(out.buf, 0, -1, false, {})
	vim.bo[out.buf].modifiable = false
	out.fresh = true
end

-- jobstart callback that passes complete lines to on_line and keeps the unfinished tail;
-- active() is false once a newer run has replaced this one
local function line_reader(active, on_line)
	local partial = ""
	local function on_data(_, data)
		if not data or not active() then
			return
		end
		data[1] = partial .. data[1]
		partial = table.remove(data)
		for _, line in ipairs(data) do
			on_line(line)
		end
	end
	local function flush()
		if partial ~= "" and active() then
			on_line(partial)
		end
		partial = ""
	end
	return on_data, flush
end

-- package summary lines that are not shown: PASS, FAIL, "ok  pkg 0.1s", "FAIL  pkg 0.1s"
local function is_summary(line)
	return line == "PASS" or line == "FAIL" or line:match("^ok%s") ~= nil or line:match("^FAIL%s") ~= nil
end

-- go test -json events -> "--- PASS: name (time)" with the test's log right below it,
-- written as go prints them when the test finishes (so subtests come before their parent),
-- except subtest names: they are shown as written in the file (see file_names).
-- "=== RUN/PAUSE/CONT/NAME" markers are dropped: every log line is already tied to its test.
local function json_renderer(names)
	local logs, results = {}, {}
	return function(line)
		local ok, ev = pcall(vim.json.decode, line)
		if not ok or type(ev) ~= "table" or not ev.Action then
			write({ line })
			return
		end
		local test = ev.Test
		if ev.Action == "output" or ev.Action == "build-output" then
			local output = (ev.Output or ""):gsub("\n$", "")
			if not test then
				-- package level: build errors, "no tests to run" warning; summary is dropped
				if not is_summary(output) then
					write({ output })
				end
			elseif output:match("^=== %u+%s") then
				return
			elseif output:match("^%s*%-%-%- %u+: ") then
				results[test] = output
			else
				logs[test] = logs[test] or {}
				table.insert(logs[test], output)
			end
		elseif test and (ev.Action == "pass" or ev.Action == "fail" or ev.Action == "skip") then
			local result = results[test] or ("--- %s: %s"):format(ev.Action:upper(), test)
			local from, to = result:find(test, 1, true)
			if from then
				result = result:sub(1, from - 1) .. display_name(test, names) .. result:sub(to + 1)
			end
			local block = { result }
			vim.list_extend(block, logs[test] or {})
			write(block)
			logs[test], results[test] = nil, nil
		end
	end
end

function M.run_nearest()
	local bufnr = vim.api.nvim_get_current_buf()
	if vim.bo[bufnr].filetype ~= "go" then
		vim.notify("go test: not a go buffer", vim.log.levels.WARN)
		return
	end
	local test, subtests = nearest(bufnr)
	if not test then
		vim.notify("go test: no Test function at cursor", vim.log.levels.WARN)
		return
	end
	-- go test reads files from disk
	vim.cmd("silent update")

	local dir = vim.fn.expand("%:p:h")
	local pattern = run_pattern(test, subtests)
	-- -json (implies -v) for grouping logs by test, see json_renderer;
	-- -parallel=1: t.Parallel() cases run one by one
	local cmd =
		{ "go", "test", "-count=1", "-json", "-parallel=1", "-tags=" .. require("go_tags"), "-run", pattern, "." }

	if out.job then
		vim.fn.jobstop(out.job)
	end
	output_win()
	clear()

	local job
	local function active()
		return out.job == job
	end
	local stdout, flush_stdout = line_reader(active, json_renderer(file_names(bufnr)))
	local stderr, flush_stderr = line_reader(active, function(line)
		write({ line })
	end)
	job = vim.fn.jobstart(cmd, {
		cwd = dir,
		on_stdout = stdout,
		on_stderr = stderr,
		on_exit = function(_, code)
			if not active() then
				return
			end
			flush_stdout()
			flush_stderr()
			out.job = nil
			local status = code == 0 and "PASS" or "FAIL"
			vim.notify(
				("go test %s: %s"):format(status, pattern),
				code == 0 and vim.log.levels.INFO or vim.log.levels.ERROR
			)
		end,
	})
	out.job = job
	if job <= 0 then
		out.job = nil
		write({ "failed to start go test (jobstart returned " .. job .. ")" })
	end
end

return M
