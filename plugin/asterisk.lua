if vim.g.loaded_asterisk then
  return
end
vim.g.loaded_asterisk = true

local asterisk = require('asterisk')

local mappings = {
  ['<Plug>(asterisk-*)'] = { direction = asterisk.direction.forward, do_jump = true, is_whole = true },
  ['<Plug>(asterisk-g*)'] = { direction = asterisk.direction.forward, do_jump = true, is_whole = false },
  ['<Plug>(asterisk-z*)'] = { direction = asterisk.direction.forward, do_jump = false, is_whole = true },
  ['<Plug>(asterisk-gz*)'] = { direction = asterisk.direction.forward, do_jump = false, is_whole = false },
  ['<Plug>(asterisk-#)'] = { direction = asterisk.direction.backward, do_jump = true, is_whole = true },
  ['<Plug>(asterisk-g#)'] = { direction = asterisk.direction.backward, do_jump = true, is_whole = false },
  ['<Plug>(asterisk-z#)'] = { direction = asterisk.direction.backward, do_jump = false, is_whole = true },
  ['<Plug>(asterisk-gz#)'] = { direction = asterisk.direction.backward, do_jump = false, is_whole = false },
}

for lhs, config in pairs(mappings) do
  vim.keymap.set({ 'n', 'x', 'o' }, lhs, function()
    return asterisk.do_action(vim.fn.mode(1), config)
  end, { expr = true, silent = true, desc = 'asterisk search' })
end
