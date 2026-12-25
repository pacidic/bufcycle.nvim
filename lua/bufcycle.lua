
local bt = require("detail/buffer_tracker")
local logging = require("detail/logging")
local utils = require("detail/utils")

-- internal variables
local internal = {}
internal.buffer_tracker = nil
-- END internal variables

-- free functions
-- returns nil if setup() has not been called
local function get_buffer_tracker()
  if not internal.buffer_tracker then
    utils.notify_error("setup() has not been called")
  end
  return internal.buffer_tracker
end
-- END free functions

-- api
local api = {}

api.backward = function()
  local buffer_tracker = get_buffer_tracker()
  if buffer_tracker then
    buffer_tracker:cycle("prev")
  end
end

api.forward = function()
  local buffer_tracker = get_buffer_tracker()
  if buffer_tracker then
    buffer_tracker:cycle("next")
  end
end

api.return_to_last_bufcycle_start = function()
  local buffer_tracker = get_buffer_tracker()
  if buffer_tracker then
    buffer_tracker:return_to_cycle_start()
  end
end

api.setup = function(cfg)
  cfg = cfg or {}

  local buffer_tracker_group = vim.api.nvim_create_augroup("buffer_tracker", { clear = true })

  internal.buffer_tracker = bt.BufferTracker:new(cfg.skip, cfg.enable_bounded_buffer_iteration)
  -- BufEnter has already fired for the current buffer if the plugin is loaded lazily
  internal.buffer_tracker:on_buf_enter(vim.api.nvim_get_current_buf())

  vim.api.nvim_create_autocmd("BufEnter", {
    group = buffer_tracker_group,
    pattern = "*",
    callback = function(args) internal.buffer_tracker:on_buf_enter(args.buf) end
  })

  -- Not BufUnload: with 'nohidden', buffers are unloaded whenever we switch away from them.
  -- The affected buffer is args.buf, which is not necessarily the current one.
  vim.api.nvim_create_autocmd({"BufDelete", "BufWipeout"}, {
    group = buffer_tracker_group,
    pattern = "*",
    callback = function(args) internal.buffer_tracker:on_buf_delete(args.buf) end
  })

  logging.LOG("setup: complete")
end
-- END api

return api
