-- Ghostty tab and split shortcuts.

rex.bind("ctrl+shift+n", "client.tab.new")
rex.bind("ctrl+shift+h", "client.tab.previous")
rex.bind("ctrl+shift+l", "client.tab.next")
rex.bind("ctrl+shift+[Comma]", "client.tab.move.backward")
rex.bind("ctrl+shift+[Period]", "client.tab.move.forward")

rex.bind("ctrl+shift+enter", "pane.split.down")
rex.bind("ctrl+shift+[BracketLeft]", "pane.split.right")
rex.bind("ctrl+shift+j", "pane.focus.down")
rex.bind("ctrl+shift+k", "pane.focus.up")
rex.bind("ctrl+shift+w", "client.tab.close")
rex.bind("ctrl+shift+i", "pane.close")

rex.bind("ctrl+shift+[BracketRight]", "pane.copy_mode.enter")

rex.bind("ctrl+shift+t", "client.tab.new")
rex.bind("ctrl+shift+s", "session_picker")
rex.bind("ctrl+shift+f", "repository_worktree_picker")
rex.bind("ctrl+shift+a", "pane.go_to")
