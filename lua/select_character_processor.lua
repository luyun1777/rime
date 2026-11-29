-- 以词定字
-- 原脚本 https://github.com/BlindingDark/rime-lua-select-character
local M = {}

local utf8_offset = utf8.offset
local process_results = {
  kRejected = 0, -- 表示处理器明确拒绝了这个按键，停止处理链但不返回 true
  kAccepted = 1, -- 表示处理器成功处理了这个按键，停止处理链并返回 true
  kNoop = 2, -- 表示处理器没有处理这个按键，继续传递给下一个处理器
}
function M.init(env)
  local config = env.engine.schema.config
  env.first_key = config:get_string('key_binder/select_first_character') or 'bracketleft'
  env.last_key = config:get_string('key_binder/select_last_character') or 'bracketright'
end

function M.func(key, env)
  local engine = env.engine
  local context = env.engine.context

  if not key:release() and (context:is_composing() or context:has_menu()) and (env.first_key or env.last_key) then
    local input = context.input
    local selected_candidate = context:get_selected_candidate()
    selected_candidate = selected_candidate and selected_candidate.text or input

    local selected_char
    if key:repr() == env.first_key then
      selected_char = selected_candidate:sub(1, utf8_offset(selected_candidate, 2) - 1)
    elseif key:repr() == env.last_key then
      selected_char = selected_candidate:sub(utf8_offset(selected_candidate, -1))
    else
      return process_results.kNoop
    end

    local commit_text = context:get_commit_text()
    local _, end_pos = commit_text:find(selected_candidate)
    local caret_pos = context.caret_pos

    local part1 = commit_text:sub(1, end_pos):gsub(selected_candidate, selected_char)
    local part2 = commit_text:sub(end_pos + 1)

    engine:commit_text(part1)
    context:clear()
    if caret_pos ~= #input then
      part2 = part2 .. input:sub(caret_pos + 1)
    end
    if part2 ~= '' then
      context:push_input(part2)
    end
    return process_results.kAccepted
  end
  return process_results.kNoop
end

return M
