# asterisk.nvim

Lua reimplementation of [vim-asterisk](https://github.com/haya14busa/vim-asterisk) for Neovim. Provides `*`/`#` compatible search with smartcase, visual selection search, and stay-in-place `z*` behavior. Only `<Plug>` mappings are defined; no defaults are set.

## Installation (lazy.nvim)

```lua
{
  'yuki-yano/asterisk.nvim',
  lazy = true,
}
```

## Usage

Bind the provided `<Plug>` mappings to keys you like (example mirrors Vim defaults):

```lua
vim.keymap.set({ 'n', 'x', 'o' }, '*', '<Plug>(asterisk-*)')
vim.keymap.set({ 'n', 'x', 'o' }, '#', '<Plug>(asterisk-#)')
vim.keymap.set({ 'n', 'x', 'o' }, 'g*', '<Plug>(asterisk-g*)')
vim.keymap.set({ 'n', 'x', 'o' }, 'g#', '<Plug>(asterisk-g#)')
vim.keymap.set({ 'n', 'x', 'o' }, 'z*', '<Plug>(asterisk-z*)')   -- set search without moving the cursor
vim.keymap.set({ 'n', 'x', 'o' }, 'gz*', '<Plug>(asterisk-gz*)')
vim.keymap.set({ 'n', 'x', 'o' }, 'z#', '<Plug>(asterisk-z#)')
vim.keymap.set({ 'n', 'x', 'o' }, 'gz#', '<Plug>(asterisk-gz#)')
```

- `*` / `#`: Search the word under cursor with word boundaries; respects `smartcase`.
- `g*` / `g#`: Search without word boundaries.
- `z*` / `gz*` / `z#` / `gz#`: Configure the search pattern without moving the cursor.
- Visual mode: uses the selected text as the search pattern.

## Option

- `g:asterisk_keeppos` (default: `0`): set to `1` to restore the cursor position after each search.

## License

[MIT](./LICENSE)
