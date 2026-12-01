--- 对候选项的顺序重排：
---     - 单字 -> 二字-> ··· -> LENGTH 字 -> (> LENGTH) 字
---     - 只保证局部窗口中长度<=LENGTH的有序，非全局有序
---     - 当 LENGTH <= 1 或 LIMIT <= 1 时，单字严格在先，多字词按原序透传
---     - 对特殊字符引导的候选不重排: 大写字母 `/`

local M = {}

local utf8_len = utf8.len

local LIMIT = 128 -- 窗口容量
local LENGTH = 4 -- 窗口中词的最大有序长度

---@param input Translation
---@param env Env
M.func = function(input, env)
  local text = env.engine.context.input
  -- 特殊字符（大写字母 / 符号）引导，由其他lua脚本处理，直接透传
  -- 注意：如果大写字母在方案中有正常用途，建议改为精确匹配，如 '^[NRU/]'
  if text:match('^[%u/]') then
    for cand in input:iter() do
      yield(cand)
    end
    return
  end

  if LENGTH <= 1 or LIMIT <= 1 then
    local t = {} -- 多字词缓存表
    for cand in input:iter() do
      local len = utf8_len(cand.text) or 1
      if len == 1 then
        yield(cand)
      else
        t[#t + 1] = cand
      end
    end

    for _, cand in ipairs(t) do
      yield(cand)
    end
    return
  end

  local buffer = {} -- 窗口中词的缓存
  local count = 0 -- 窗口中词的数量

  local function flush_and_reset()
    for len = 2, LENGTH + 1 do
      local bucket = buffer[len]
      if bucket then
        local length = #bucket
        for i = 1, length do
          yield(bucket[i])
        end
        buffer[len] = nil -- 断开引用，GC 回收，下窗口按需重建
      end
    end
  end

  for cand in input:iter() do
    local len = utf8_len(cand.text) or 1 -- 非法 UTF-8 按单字处理

    if len == 1 then
      yield(cand)
    else
      if count >= LIMIT then
        flush_and_reset()
        count = 0
      end

      local bucket_idx = (len > LENGTH) and (LENGTH + 1) or len
      local bucket = buffer[bucket_idx]

      if not bucket then
        bucket = {}
        buffer[bucket_idx] = bucket
      end

      bucket[#bucket + 1] = cand
      count = count + 1
    end
  end

  flush_and_reset()
end

return M
