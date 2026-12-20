# Zed keyboard guide

Start in Vim normal mode. Press **Space** and pause for 300 ms to show the shortcut menu in the lower right. Type **f** to see file commands or press **Esc** to cancel. You can also pause after **Ctrl-a**. Press **Space s k** to open the keymap editor.

## Move around

| Keys | Action |
| --- | --- |
| `Ctrl-h/j/k/l` | Focus the pane to the left, below, above or right |
| `Space -` / `Space \|` | Split below / right |
| `Ctrl-arrows` / `Space s e` | Resize / equalize panes |
| `Space w w` / `Space w m` | Previous pane / zoom |
| `[b` / `]b` / `Space ,` | Previous tab / next tab / tab switcher |
| `Space b d` / `Space b r` | Close active tab / reopen closed tab |
| `Space b o` / `Space b a` | Close other tabs / all tabs in this pane |
| `Space w d` / `Space d w` | Close the active tab, removing the split when empty |

**tmux** — Press `Ctrl-a`, then `-` or `|` to split, `m` to zoom, or uppercase `H/J/K/L` to resize. Repeat the prefix for each resize. `Ctrl-a Ctrl-a` increments a number.

## Find and edit

In the editor or file tree, `Space f` waits for the next key. Press `f` again to open the finder. In the tree, use `Enter` to open the selected file.

On saved files, the three copy shortcuts show a brief desktop notification with the text copied to the clipboard.

| Keys | Action |
| --- | --- |
| `Ctrl-p` | Copy the current file path, shortening the home directory to `~` |
| `Ctrl-t` | Copy the path relative to the project root |
| `Ctrl-n` | Copy the filename with its extension |
| `Space f f` / `Space f r` | Open the file finder, which includes recent files |
| `Ctrl-j/k` in a picker | Move down / up |
| `Ctrl-v` / `Ctrl-h` in the file finder | Open right / below |
| `Space f e` | Show or hide the file tree from the editor or tree |
| `Space q p` | Recent projects |
| `Space /` / `Space s w` | Project search / search from the word or selection |
| `Space s b` / `Space s S` / `Space s a` | Search buffer / file outline / project symbols |
| `Space :` / `Space s R` | Command palette / reopen last picker |
| `s` / `m` | Jump to a labeled word / matching bracket or quote |
| `jk` or `;;` in insert mode | Return to normal mode |
| `Alt-j/k` / `Ctrl-s` | Move lines / save in normal, insert or visual mode |
| `Space f p` / `Space f q` | Format / save and close the active tab |
| `Space v v` / `Space c a` | Select / copy the entire file |
| `Space y` + motion / `Space Y` / `Space p` | Clipboard yank / yank line / paste |
| `gd` / `gD` / `gi` / `gy` / `gr` | Definition / declaration / implementation / type / references |
| `K` / `Space r n` / `Space l a` | Hover / rename / code actions |
| `[d` / `]d` / `Space s d` | Previous diagnostic / next diagnostic / project diagnostics |

## Git and terminals

Open a project folder so the tasks have a working directory. The tasks open in center tabs. Inside terminals, the shell or running application receives `Ctrl-a` and `Ctrl-h/j/k/l`.

| Keys | Action |
| --- | --- |
| `Space l g` / `Space g c` | Lazygit / Lazygit commit log |
| `Space g s` / `Space g d` | Zed Git panel / project diff |
| `[h` / `]h` / `Space h p` | Previous hunk / next hunk / toggle inline diff |
| `Space h s` / `Space h r` / `Space h b` | Toggle staging / restore changes / blame |
| `Space g w` | Watch the diff with Hunk |
| `Alt-/` | Show or hide the terminal panel |
| `Space t e` | Toggle terminal panel focus |
| `Space t n` / `Space t r` | New terminal / task picker |
