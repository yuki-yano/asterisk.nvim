local M = {}

local TRUE = true
local FALSE = false
local INT_MAX = 2147483647
local DIRECTION = { forward = 1, backward = 0 }

local state = {
  view = nil,
  eventignore = nil,
}

local function default_config()
  return {
    direction = DIRECTION.forward,
    do_jump = TRUE,
    is_whole = TRUE,
    keeppos = vim.g.asterisk_keeppos == 1,
  }
end

local function is_visual(mode)
  return mode:find('[vV\022]') ~= nil
end

local function is_exclusive()
  return vim.o.selection == 'exclusive'
end

local function compare_pos(a, b)
  if a[1] == b[1] then
    if a[2] == b[2] then
      return 0
    end
    return a[2] > b[2] and 1 or -1
  end
  return a[1] > b[1] and 1 or -1
end

local function sort_pos(pos_list)
  local first, second = pos_list[1], pos_list[2]
  if compare_pos(first, second) <= 0 then
    return first, second
  end
  return second, first
end

local function getcoord(expr)
  local pos = vim.fn.getpos(expr)
  return { pos[2], pos[3] }
end

local function get_pos_char(pos)
  local line, col
  if type(pos) == 'table' then
    line, col = pos[1], pos[2]
  else
    local coord = getcoord(pos)
    line, col = coord[1], coord[2]
  end
  return vim.fn.matchstr(vim.fn.getline(line), '.', col - 1)
end

local function get_multi_col(expr)
  local col = vim.fn.col(expr)
  local char = get_pos_char(expr)
  return col + vim.fn.strlen(char) - 1
end

local function escape_pattern(str)
  return vim.fn.escape(str, [[~"\.^$[]*]])
end

local function is_keyword_char(char)
  return vim.fn.match(char, [[\k]]) ~= -1
end

local function curswant()
  return vim.fn.winsaveview().curswant
end

local function get_col_in_visual(pos)
  local target = pos
  local other = pos == '.' and 'v' or '.'
  local col = vim.fn.col(target)
  local compare = compare_pos(getcoord(target), getcoord(other))
  local target_col = col - (is_exclusive() and 1 or 0)
  if target_col < 1 then
    target_col = 1
  end
  local delta = compare > 0 and vim.fn.strlen(get_pos_char({ vim.fn.line(target), target_col })) - 1 or 0
  return col + delta
end

local function sort_num(a, b)
  return a < b
end

local function count_char(from_col, to_col)
  if to_col < from_col then
    return 0
  end
  local segment = vim.fn.getline('.'):sub(from_col, to_col)
  return #vim.fn.split(segment, [[\zs]]) - 1
end

local function get_pos_in_cword(cword, mode)
  local current_mode = mode or vim.fn.mode(1)
  if is_visual(current_mode) or not is_keyword_char(get_pos_char('.')) then
    return 0
  end
  local search_pos = vim.fn.searchpos(cword, 'bcn')
  local from_col = search_pos[2]
  local to_col = get_multi_col('.')
  return count_char(from_col, to_col)
end

local function is_head_of_cword(cword)
  return get_pos_in_cword(cword) == 0
end

local function generate_echo_cmd(message)
  local escaped = vim.fn.escape(message, [["]])
  return string.format([[echo "%s"]], escaped)
end

local function generate_error_cmd(is_visual_mode)
  local msg = 'asterisk.vim: No selected string'
  if is_visual_mode then
    return string.format([[<Esc>:echohl ErrorMsg | echom '%s' | echohl None<CR>]], msg)
  end
  return '*'
end

local function set_view(view)
  state.view = view
end

local function set_event_ignore()
  state.eventignore = vim.o.eventignore
  local events = { 'CursorMoved' }
  if vim.fn.exists('##CmdlineEnter') == 1 then
    table.insert(events, 'CmdlineEnter')
    table.insert(events, 'CmdlineLeave')
  end
  vim.o.eventignore = table.concat(events, ',')
end

local function restore_event_ignore()
  if state.eventignore then
    vim.o.eventignore = state.eventignore
  end
end

function M.restore()
  if state.view then
    vim.fn.winrestview(state.view)
  end
  restore_event_ignore()
end

local function generate_restore_cmd()
  set_view(vim.fn.winsaveview())
  set_event_ignore()
  return [[lua require('asterisk').restore()]]
end

local function cword_pattern(cword, config)
  if config.is_whole and vim.fn.match(cword, [[\k]]) ~= -1 then
    return string.format([[\<%s\>]], cword)
  end
  return cword
end

local function sort_num_values(values)
  table.sort(values, sort_num)
  return values
end

local function convert_visual_pattern(text, config)
  local type_char = config.direction == DIRECTION.forward and '/' or '?'
  local pre, post = '', ''
  if config.is_whole then
    local head_pos, tail_pos = sort_pos({ getcoord('.'), getcoord('v') })
    local head = vim.fn.matchstr(text, '^.')
    local is_head_multibyte = vim.fn.strlen(head) > 1
    local l, col = head_pos[1], head_pos[2]
    local line = vim.fn.getline(l)
    local before = line:sub(1, math.max(col - 2, 0))
    local outer = vim.fn.matchstr(before, '.$')
    local head_is_keyword = vim.fn.match(text, [[^\k]]) ~= -1
    local head_is_outer_different = outer ~= '' and vim.fn.strlen(outer) ~= vim.fn.strlen(head)
    local head_on_boundary = not is_head_multibyte and (col == 1 or vim.fn.match(before, [[\k$]]) == -1)
    if head_is_keyword and (head_is_outer_different or head_on_boundary) then
      pre = [[\<]]
    end

    local tail = vim.fn.matchstr(text, '.$')
    local is_tail_multibyte = vim.fn.strlen(tail) > 1
    l, col = tail_pos[1], tail_pos[2]
    if is_exclusive() and head_pos[1] ~= tail_pos[1] then
      col = col - 1
    else
      col = col + vim.fn.strlen(tail) - 1
    end
    line = vim.fn.getline(l)
    local after = line:sub(col)
    outer = vim.fn.matchstr(after, '^.')
    local tail_is_keyword = vim.fn.match(text, [[\k$]]) ~= -1
    local tail_is_outer_different = outer ~= '' and vim.fn.strlen(outer) ~= vim.fn.strlen(tail)
    local tail_on_boundary = not is_tail_multibyte
      and (col == vim.fn.strlen(line) or vim.fn.match(after, [[^\k]]) == -1)
    if tail_is_keyword and (tail_is_outer_different or tail_on_boundary) then
      post = [[\>]]
    end
  end

  local escaped = vim.fn.escape(text, [[\]] .. type_char)
  escaped = escaped:gsub('\n', [[\n]]):gsub('\r', [[\r]])
  return '\\V' .. pre .. escaped .. post
end

local function get_selected_text(mode)
  local end_col = curswant() == INT_MAX and INT_MAX or get_col_in_visual('.')
  local current_pos = { vim.fn.line('.'), end_col }
  local other_pos = { vim.fn.line('v'), get_col_in_visual('v') }
  local begin_pos, end_pos = sort_pos({ current_pos, other_pos })
  local exclusive = is_exclusive() and begin_pos[2] ~= end_pos[2]

  if mode == '\22' then
    local min_c, max_c = unpack(sort_num_values({ begin_pos[2], end_pos[2] }))
    if exclusive then
      max_c = max_c - 1
    end
    local start_col = math.max(min_c, 1)
    local end_col = math.max(max_c, start_col)
    local lines = {}
    for l = begin_pos[1], end_pos[1] do
      local line = vim.fn.getline(l)
      lines[#lines + 1] = line:sub(start_col, end_col)
    end
    return table.concat(lines, '\n')
  elseif mode == 'V' then
    local lines = vim.fn.getline(begin_pos[1], end_pos[1])
    return table.concat(lines, '\n') .. '\n'
  else
    local start_col = math.max(begin_pos[2], 1)
    local finish_col = math.max(end_pos[2], start_col)
    if exclusive and (begin_pos[1] ~= end_pos[1] or begin_pos[2] ~= end_pos[2]) then
      finish_col = finish_col - 1
    end
    local lines = {}
    if begin_pos[1] == end_pos[1] then
      lines[1] = vim.fn.getline(begin_pos[1]):sub(start_col, finish_col)
    else
      lines[1] = vim.fn.getline(begin_pos[1]):sub(start_col)
      for l = begin_pos[1] + 1, end_pos[1] - 1 do
        lines[#lines + 1] = vim.fn.getline(l)
      end
      lines[#lines + 1] = vim.fn.getline(end_pos[1]):sub(1, finish_col)
    end
    return table.concat(lines, '\n')
  end
end

local function set_search(pattern)
  vim.fn.setreg('/', pattern)
  vim.fn.histadd('/', pattern)
end

local function generate_set_search_cmd(pattern, mode, config)
  local hlsearch = 'let &hlsearch=&hlsearch'
  local searchforward = string.format('let v:searchforward = %d', config.direction)
  local echo = generate_echo_cmd(pattern)
  local esc = mode ~= 'n' and '<Esc>' or ''
  return string.format('%s:<C-u>%s<CR>:%s<CR>:%s<CR>', esc, hlsearch, searchforward, echo)
end

local function should_plus_one_count(cword, config, mode)
  if is_visual(mode) then
    return config.direction == DIRECTION.backward and TRUE or FALSE
  end
  if config.direction == DIRECTION.backward then
    return is_keyword_char(get_pos_char('.')) and not is_head_of_cword(cword) and not config.keeppos
  end
  return not is_keyword_char(get_pos_char('.'))
end

function M.do_action(mode, user_config)
  local config = vim.tbl_extend('force', default_config(), user_config or {})
  local visual = is_visual(mode)
  local cword = visual and get_selected_text(mode) or escape_pattern(vim.fn.expand('<cword>'))
  if cword == '' then
    return generate_error_cmd(visual)
  end

  local plus_one = should_plus_one_count(cword, config, mode)
  local maybe_count = plus_one and tostring(vim.v.count1 + 1) or ''
  local pre = (visual or plus_one) and ('<Esc>' .. maybe_count) or ''
  local pattern = visual and convert_visual_pattern(cword, config) or cword_pattern(cword, config)
  local key = config.direction == DIRECTION.forward and '/' or '?'
  local offset = config.keeppos and get_pos_in_cword(cword, mode) or 0
  local pattern_offseted = offset == 0 and pattern or (pattern .. key .. 's+' .. offset)
  local search_cmd = pre .. key .. pattern_offseted

  if config.do_jump then
    return search_cmd .. '<CR>'
  elseif config.keeppos and offset ~= 0 then
    local premove = (mode ~= 'n' and '<Esc>' or '') .. 'm`' .. (config.direction == DIRECTION.forward and '0' or '$')
    local aftermove = '``'
    local restore = generate_restore_cmd()
    local echo = generate_echo_cmd(pattern_offseted)
    return string.format('%s%s<CR>%s:%s<CR>:%s<CR>', premove, search_cmd, aftermove, restore, echo)
  else
    set_search(pattern)
    return generate_set_search_cmd(pattern, mode, config)
  end
end

M.direction = DIRECTION
M['do'] = M.do_action

return M
