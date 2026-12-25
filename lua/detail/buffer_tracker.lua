
local bit = require("detail/bounded_iter")
local cit = require("detail/circular_iter")
local logging = require("detail/logging")
local utils = require("detail/utils")

local BufferTracker = {}
BufferTracker.__index = BufferTracker

-- private functions

-- Only listed buffers holding regular files can be cycled to.
local function should_track_buffer(bufnr, skip_func)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    return false
  end

  -- buflisted is unset by :bdelete, buftype is set for e.g. scratch, quickfix and terminal buffers
  if not vim.bo[bufnr].buflisted or vim.bo[bufnr].buftype ~= "" then
    return false
  end

  return not (skip_func and skip_func(bufnr))
end

-- returns true on success
local function switch_to_buffer(bufnr)
  local ok, err = pcall(vim.api.nvim_set_current_buf, bufnr)
  if not ok then
    utils.notify_error(tostring(err))
  end
  return ok
end
-- END private functions

-- If bounded is true, cycling stops at either end of the history rather than wrapping around.
function BufferTracker:new(skip_func, bounded)
  return setmetatable({
    -- every entered buffer exactly once, least recently visited first
    history_ = {},
    -- set while cycling, its value is the buffer that was last cycled to
    cycle_iter_ = nil,
    -- the buffer where cycling was last started, kept after cycling ends
    cycle_start_bufnr_ = nil,
    -- buffer entered by other means while cycling, see resolve_pending_
    pending_bufnr_ = nil,
    skip_func_ = skip_func,
    bounded_ = bounded
  }, self)
end

function BufferTracker:remove_(bufnr)
  for i, tracked_bufnr in ipairs(self.history_) do
    if tracked_bufnr == bufnr then
      table.remove(self.history_, i)
      return
    end
  end
end

-- makes bufnr the most recently visited buffer
function BufferTracker:visit_(bufnr)
  self:remove_(bufnr)
  if vim.api.nvim_buf_is_valid(bufnr) then
    table.insert(self.history_, bufnr)
  end
end

-- Ends cycling if the buffer entered since the last cycle step is a regular one.
-- Buffers we cannot cycle to, e.g. file explorers, do not interrupt cycling.
function BufferTracker:resolve_pending_()
  local bufnr = self.pending_bufnr_
  self.pending_bufnr_ = nil

  if bufnr and should_track_buffer(bufnr, self.skip_func_) then
    -- a jump occurred, cycling ends at the buffer we jumped from
    self:visit_(self.cycle_iter_:value())
    self:visit_(bufnr)
    self.cycle_iter_ = nil
  end
end

function BufferTracker:on_buf_enter(bufnr)
  logging.LOG("on_buf_enter: %s", bufnr)

  if self.pending_bufnr_ ~= bufnr then
    self:resolve_pending_()
  end

  if not self.cycle_iter_ then
    self:visit_(bufnr)
  elseif self.cycle_iter_:value() ~= bufnr then
    -- Not opened via forward/backward. Whether this ends cycling is decided later,
    -- since options such as the filetype may not have been set yet.
    self.pending_bufnr_ = bufnr
  end
  -- Otherwise we are at the buffer that was cycled to. The history is left alone
  -- until cycling ends, so that buffers we pass through do not count as visited.
end

function BufferTracker:on_buf_delete(bufnr)
  logging.LOG("on_buf_delete: %s", bufnr)
  self:remove_(bufnr)
end

-- Returns an iterator over the buffers that can be cycled to, ordered from least
-- to most recently visited. It is positioned at the most recently visited one,
-- i.e. at the current buffer if that is one we can cycle to.
-- The user-supplied skip function is evaluated here rather than when entering
-- the buffer, to ensure that e.g. the filetype has been set.
function BufferTracker:make_iter_()
  local bufnrs = {}
  for _, bufnr in ipairs(self.history_) do
    if should_track_buffer(bufnr, self.skip_func_) then
      table.insert(bufnrs, bufnr)
    end
  end

  if self.bounded_ then
    return bit.BoundedIter:new(bufnrs, #bufnrs)
  end
  return cit.CircularIter:new(bufnrs, #bufnrs)
end

-- direction is either "prev" or "next"
function BufferTracker:cycle(direction)
  local current_bufnr = vim.api.nvim_get_current_buf()
  -- usually a no-op, but BufEnter may have been suppressed, e.g. by :noautocmd
  self:on_buf_enter(current_bufnr)
  self:resolve_pending_()

  local iter = self.cycle_iter_ or self:make_iter_()
  local start_idx = iter.idx_
  local start_bufnr = iter:value()

  -- If we are in e.g. a file explorer, first return to the file we came from.
  local is_away = start_bufnr ~= current_bufnr

  for i = 1, iter:len() do
    local bufnr = (is_away and i == 1) and start_bufnr or iter[direction](iter)

    -- buffers may have been deleted since cycling started
    if bufnr ~= current_bufnr and should_track_buffer(bufnr, self.skip_func_) then
      logging.LOG("cycle: %s, switching to %s", direction, bufnr)

      local previous_iter = self.cycle_iter_
      self.cycle_iter_ = iter

      if not switch_to_buffer(bufnr) and vim.api.nvim_get_current_buf() == current_bufnr then
        -- we did not move, e.g. due to unsaved changes with 'nohidden', or 'winfixbuf'
        iter.idx_ = start_idx
        self.cycle_iter_ = previous_iter
      elseif not previous_iter then
        self.cycle_start_bufnr_ = start_bufnr
      end
      return
    end
  end

  iter.idx_ = start_idx
end

-- Returns to the buffer where cycling was last started. As this is not a cycle
-- step, on_buf_enter treats it like opening that buffer by any other means.
function BufferTracker:return_to_cycle_start()
  local bufnr = self.cycle_start_bufnr_
  if bufnr and should_track_buffer(bufnr, self.skip_func_) then
    logging.LOG("return_to_cycle_start: switching to %s", bufnr)
    switch_to_buffer(bufnr)
  end
end

local M_ = {}
M_.BufferTracker = BufferTracker

return M_
