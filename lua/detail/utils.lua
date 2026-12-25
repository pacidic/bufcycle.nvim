
local utils = {}
utils.circular_idx = function(idx, sz) return (idx - 1) % sz + 1 end

utils.circular_inc = function(idx, sz) return idx % sz + 1 end

utils.circular_dec = function(idx, sz) return (idx - 2) % sz + 1 end

utils.bounded_idx = function(idx, sz)
  if idx < 1 then
    return 1
  end

  if idx > sz then
    return sz
  end

  return idx
end

utils.notify_error = function(msg)
  vim.notify("bufcycle: " .. msg, vim.log.levels.ERROR)
end

return utils
