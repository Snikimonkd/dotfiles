-- nvim-tree git glyphs (renderer.icons.glyphs.git)
local staged, unstaged, renamed, untracked, ignored = "✓", "✗", "➜", "★", "◌"
local deleted, unmerged = "\u{f458}", "\u{e727}"

return {
	{
		-- file explorer
		"stevearc/oil.nvim",
		opts = {
			default_file_explorer = false,
			keymaps = {
				["<Esc>"] = { "actions.close", mode = "n", nowait = true },
			},
			-- same glyphs as nvim-tree: its closed folder and the devicons default file
			columns = {
				{ "icon", directory = "\u{e5ff}", default_file = "\u{f0f6}" },
			},
			-- two sign columns for oil-git-status
			win_options = {
				signcolumn = "yes:2",
			},
			-- border comes from vim.o.winborder
			float = {
				-- same ratios as the nvim-tree float
				max_width = 0.5,
				max_height = 0.8,
			},
			view_options = {
				show_hidden = true,
			},
		},
	},
	{
		-- git status in two sign columns, index and working tree, like `git status --short`;
		-- glyphs and colors are taken from nvim-tree
		"refractalize/oil-git-status.nvim",
		dependencies = { "stevearc/oil.nvim" },
		config = function()
			require("oil-git-status").setup({
				show_ignored = true,
				-- untracked and ignored are shown only in the working tree column
				symbols = {
					index = {
						A = staged,
						M = staged,
						C = staged,
						T = staged,
						R = renamed,
						D = deleted,
						U = unmerged,
						["?"] = " ",
						["!"] = " ",
					},
					working_tree = {
						M = unstaged,
						T = unstaged,
						C = unstaged,
						A = untracked,
						["?"] = untracked,
						R = renamed,
						D = deleted,
						U = unmerged,
						["!"] = ignored,
					},
				},
			})

			-- status -> nvim-tree icon group, OilGitStatus<column><status> -> NvimTreeGit<group>Icon
			local links = {
				Index = {
					Added = "Staged",
					Modified = "Staged",
					Copied = "Staged",
					TypeChanged = "Staged",
					Renamed = "Renamed",
					Deleted = "Deleted",
					Unmerged = "Merge",
				},
				WorkingTree = {
					Modified = "Dirty",
					TypeChanged = "Dirty",
					Copied = "Dirty",
					Added = "New",
					Untracked = "New",
					Renamed = "Renamed",
					Deleted = "Deleted",
					Unmerged = "Merge",
					Ignored = "Ignored",
				},
			}
			local function set_links()
				for column, groups in pairs(links) do
					for status, group in pairs(groups) do
						vim.api.nvim_set_hl(
							0,
							"OilGitStatus" .. column .. status,
							{ link = "NvimTreeGit" .. group .. "Icon" }
						)
					end
				end
			end
			set_links()
			-- :colorscheme clears them
			vim.api.nvim_create_autocmd("ColorScheme", { callback = set_links })
		end,
	},
}
