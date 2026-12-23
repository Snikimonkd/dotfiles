return {
	{
		"neovim/nvim-lspconfig",
		dependencies = {
			"nvim-lua/plenary.nvim",
			-- sets capabilities for all servers via vim.lsp.config("*")
			"saghen/blink.cmp",
		},
		config = function()
			-- float border comes from vim.o.winborder
			vim.diagnostic.config({
				-- show float after default [d ]d [D ]D jumps
				jump = {
					on_jump = function(_, bufnr)
						vim.diagnostic.open_float({ bufnr = bufnr, scope = "cursor", focus = false })
					end,
				},
				underline = false,
				virtual_text = true,
			})

			vim.keymap.set("n", "<leader>e", vim.diagnostic.open_float)
			vim.keymap.set("n", "<leader>Q", vim.diagnostic.setloclist)

			-- K is the default vim.lsp.buf.hover()
			vim.api.nvim_create_autocmd("LspAttach", {
				callback = function(args)
					local bufopts = { silent = true, buffer = args.buf }
					vim.keymap.set("n", "gd", vim.lsp.buf.definition, bufopts)
					-- not <C-k>: it is tmux-navigator up
					vim.keymap.set("n", "gK", vim.lsp.buf.signature_help, bufopts)
					vim.keymap.set("n", "<space>D", vim.lsp.buf.type_definition, bufopts)
					vim.keymap.set("n", "<space>rn", vim.lsp.buf.rename, bufopts)
					vim.keymap.set("n", "<space>ca", vim.lsp.buf.code_action, bufopts)
					-- same formatters as on save
					vim.keymap.set("n", "<space>of", function()
						require("conform").format({ async = true })
					end, bufopts)

					-- off by default in nvim, kinds are chosen in server settings (gopls hints/codelenses)
					vim.lsp.inlay_hint.enable(true, { bufnr = args.buf })
					vim.lsp.codelens.enable(true, { bufnr = args.buf })
				end,
			})

			-- only overrides of nvim-lspconfig defaults below

			vim.lsp.config("c3_lsp", {
				filetypes = { "c3", "c3i", "c3t", "c3l" },
			})

			vim.lsp.config("gopls", {
				-- gomod: diagnostics and formatting in go.mod (its codelenses are off below)
				filetypes = { "go", "gomod" },
				settings = {
					gopls = {
						-- no gofumpt: go is formatted by conform (gofmt chain)
						buildFlags = { "-tags=" .. require("go_tags") },
						analyses = {
							-- staticcheck: "at least one file in a package should have a package comment"
							ST1000 = false,
							appendclipped = true,
							shadow = true,
							slicesdelete = true,
						},
						codelenses = {
							-- go generate
							generate = false,
							-- "run test" shows only "N / N tests failed", use <leader>gt (go_test/runner.lua)
							test = false,
							-- go.mod lenses: tidy, vendor, upgrades, govulncheck (the last one is on by default)
							tidy = false,
							vendor = false,
							upgrade_dependency = false,
							run_govulncheck = false,
						},
						hints = {
							constantValues = true,
							ignoredError = true,
						},
						staticcheck = true,
						-- nvim-lspconfig enables semantic tokens by default.
						semanticTokens = false,
						-- suppress govulncheck prompts when dependencies change
						vulncheck = "Off",
					},
				},
			})

			vim.lsp.config("buf_ls", {
				filetypes = { "proto" },
			})

			vim.lsp.config("graphql", {
				filetypes = { "graphql" },
			})

			vim.lsp.config("ols", {
				init_options = {
					collections = {
						{
							name = vim.fs.basename(vim.fn.getcwd()),
							path = vim.fn.getcwd(),
						},
					},
				},
			})

			vim.lsp.config("zls", {
				filetypes = { "zig" },
			})

			vim.lsp.config("pyright", {
				-- pyright takes python from PATH (system 3.9), point it at the poetry venv of the project
				before_init = function(_, config)
					if not config.root_dir or not vim.uv.fs_stat(config.root_dir .. "/poetry.lock") then
						return
					end
					local out = vim.system(
						{ "poetry", "env", "info", "--path" },
						{ cwd = config.root_dir, text = true }
					)
						:wait()
					if out.code == 0 then
						config.settings.python.pythonPath = vim.trim(out.stdout) .. "/bin/python"
					end
				end,
			})

			vim.lsp.config("lua_ls", {
				-- and lua settings work only from here
				settings = {
					Lua = {
						hint = {
							enable = false,
						},
						-- nvim-lspconfig enables "N references" lenses, too noisy
						codeLens = {
							enable = false,
						},
						-- make the language server recognize "vim" global
						diagnostics = {
							globals = { "vim" },
						},
						workspace = {
							-- make language server aware of runtime files
							library = {
								[vim.fn.expand("$VIMRUNTIME/lua")] = true,
								[vim.fn.stdpath("config") .. "/lua"] = true,
							},
						},
					},
				},
			})

			vim.lsp.enable({
				"c3_lsp",
				"gopls",
				"buf_ls",
				"graphql",
				"ols",
				"zls",
				"clangd",
				"pyright",
				"lua_ls",
			})
		end,
	},
}
