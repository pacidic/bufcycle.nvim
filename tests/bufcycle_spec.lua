-- End-to-end tests, see README.md for how to run them.

local bufcycle = require("bufcycle")

local function edit(...)
  for _, name in ipairs({...}) do
    vim.cmd.edit(name)
  end
end

local function current()
  return vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ":t")
end

-- calls func n times, returns the names of all buffers seen, including the initial one
local function walk(func, n)
  local names = { current() }
  for _ = 1, n do
    func()
    table.insert(names, current())
  end
  return table.concat(names, " ")
end

local function open_scratch(name)
  vim.cmd.edit(name)
  vim.bo.buftype = "nofile"
  vim.bo.bufhidden = "hide"
end

describe("bufcycle", function()
  local notify = vim.notify
  local original_dir = vim.fn.getcwd()
  local tmp_dir

  before_each(function()
    vim.o.hidden = true
    vim.o.swapfile = false
    vim.cmd("silent! only! | silent! %bwipeout!")
    tmp_dir = vim.fn.tempname()
    vim.fn.mkdir(tmp_dir, "p")
    vim.cmd.cd(tmp_dir)
    bufcycle.setup()
  end)

  after_each(function()
    vim.notify = notify
    vim.o.hidden = true
    vim.cmd.cd(original_dir)
    vim.fn.delete(tmp_dir, "rf")
  end)

  it("cycles backward and forward, wrapping around", function()
    edit("a", "b", "c")
    assert.are.equal("c b a c", walk(bufcycle.backward, 3))
    assert.are.equal("c a b c", walk(bufcycle.forward, 3))
  end)

  it("does nothing if there is nowhere to go", function()
    edit("a")
    assert.are.equal("a a", walk(bufcycle.backward, 1))
    assert.are.equal("a a", walk(bufcycle.forward, 1))
  end)

  it("can start cycling forward, wrapping around to the oldest file", function()
    edit("a", "b", "c")
    assert.are.equal("c a b c a", walk(bufcycle.forward, 4))
    assert.are.equal("a c b", walk(bufcycle.backward, 2))
  end)

  it("lists a revisited buffer only once", function()
    edit("a", "b", "a", "c")
    assert.are.equal("c a b c", walk(bufcycle.backward, 3))
  end)

  it("does not count buffers passed through while cycling as visited", function()
    edit("a", "b", "c", "d")
    assert.are.equal("d c b", walk(bufcycle.backward, 2))
    edit("e")
    assert.are.equal("e b d c a e", walk(bufcycle.backward, 5))
  end)

  it("forgets deleted buffers", function()
    edit("a", "b", "c")
    vim.cmd.bdelete("b")
    assert.are.equal("c a c", walk(bufcycle.backward, 2))
  end)

  it("handles buffers being deleted while cycling", function()
    edit("a", "b", "c", "d")
    bufcycle.backward()
    vim.cmd.bwipeout("b")
    assert.are.equal("c a d c", walk(bufcycle.backward, 3))
  end)

  it("handles the current buffer being deleted while cycling", function()
    edit("a", "b", "c")
    bufcycle.backward()
    vim.cmd.bdelete()
    for _ = 1, 4 do
      bufcycle.backward()
      assert.are_not.equal("b", current())
    end
  end)

  it("tracks a buffer again when it is reopened", function()
    edit("a", "b", "c")
    vim.cmd.bdelete("a")
    edit("a")
    assert.are.equal("a c b a", walk(bufcycle.backward, 3))
  end)

  it("keeps the history when buffers are unloaded or reloaded", function()
    vim.o.hidden = false
    edit("a", "b", "c")
    vim.cmd.edit()
    assert.are.equal("c b a c", walk(bufcycle.backward, 3))
  end)

  it("never cycles to scratch buffers", function()
    edit("a")
    open_scratch("scratch")
    edit("b")
    assert.are.equal("b a b", walk(bufcycle.backward, 2))
  end)

  it("returns to the most recent file from a scratch buffer", function()
    edit("a", "b")
    open_scratch("scratch")
    assert.are.equal("scratch b a b", walk(bufcycle.backward, 3))
  end)

  it("returns to the most recent file from a scratch buffer when going forward", function()
    edit("a", "b", "c")
    open_scratch("scratch")
    assert.are.equal("scratch c a b", walk(bufcycle.forward, 3))
  end)

  it("does nothing in a scratch buffer if there are no files", function()
    vim.bo.buftype = "nofile"
    assert.are.equal(" ", walk(bufcycle.forward, 1))
    assert.are.equal(" ", walk(bufcycle.backward, 1))
  end)

  it("honours the skip function, including for unloaded buffers", function()
    vim.o.hidden = false
    bufcycle.setup({ skip = function(bufnr) return vim.bo[bufnr].filetype == "skipme" end })
    edit("a", "b")
    vim.bo.filetype = "skipme"
    edit("c")
    assert.are.equal("c a c", walk(bufcycle.backward, 2))
  end)

  it("keeps its position if switching fails", function()
    local n_errors = 0
    vim.notify = function() n_errors = n_errors + 1 end
    vim.o.hidden = false
    edit("a", "b", "c")
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "unsaved" })
    assert.are.equal("c c c", walk(bufcycle.backward, 2))
    assert.are.equal(2, n_errors)
    vim.bo.modified = false
    assert.are.equal("c b a", walk(bufcycle.backward, 2))
  end)

  it("tracks the buffer that is current when calling setup", function()
    edit("a")
    bufcycle.setup()
    edit("b")
    assert.are.equal("b a", walk(bufcycle.backward, 1))
  end)

  it("notices buffers entered without autocommands", function()
    edit("a", "b", "c")
    bufcycle.backward()
    vim.cmd("noautocmd buffer a")
    assert.are.equal("a b c a", walk(bufcycle.backward, 3))
  end)

  it("tracks buffers entered by switching windows", function()
    edit("a", "b")
    vim.cmd.split("c")
    vim.cmd.wincmd("p")
    assert.are.equal("b c a b", walk(bufcycle.backward, 3))
  end)

  it("stops at either end of the history if bounded iteration is enabled", function()
    bufcycle.setup({ enable_bounded_buffer_iteration = true })
    edit("a", "b", "c")
    assert.are.equal("c c", walk(bufcycle.forward, 1))
    assert.are.equal("c b a a a", walk(bufcycle.backward, 4))
    assert.are.equal("a b c c", walk(bufcycle.forward, 3))
  end)

  it("returns to the file where cycling was last started", function()
    edit("a", "b", "c", "d")
    assert.are.equal("d c b", walk(bufcycle.backward, 2))
    assert.are.equal("b d", walk(bufcycle.return_to_last_bufcycle_start, 1))
    edit("e")
    assert.are.equal("e d", walk(bufcycle.return_to_last_bufcycle_start, 1))
  end)

  it("ends cycling when returning to where it was started", function()
    edit("a", "b", "c", "d")
    walk(bufcycle.backward, 2)
    bufcycle.return_to_last_bufcycle_start()
    assert.are.equal("d b c a d", walk(bufcycle.backward, 4))
  end)

  it("does not return to where cycling was started if there is no such file", function()
    edit("a", "b", "c")
    assert.are.equal("c c", walk(bufcycle.return_to_last_bufcycle_start, 1))
    bufcycle.backward()
    vim.cmd.bdelete("c")
    assert.are.equal("b b", walk(bufcycle.return_to_last_bufcycle_start, 1))
  end)

  describe("when interrupted while cycling", function()
    before_each(function()
      edit("a", "b", "c", "d")
      assert.are.equal("d c b", walk(bufcycle.backward, 2))
    end)

    it("continues after visiting a scratch buffer", function()
      open_scratch("scratch")
      vim.cmd.buffer("b")
      assert.are.equal("b c d", walk(bufcycle.forward, 2))
    end)

    it("continues after visiting a scratch window that is wiped on closing", function()
      vim.cmd.new()
      vim.bo.buftype = "nofile"
      vim.bo.bufhidden = "wipe"
      vim.cmd.close()
      assert.are.equal("b a d", walk(bufcycle.backward, 2))
    end)

    it("continues after visiting a skipped buffer", function()
      bufcycle.setup({ skip = function(bufnr) return vim.bo[bufnr].filetype == "skipme" end })
      edit("a", "b", "c", "d")
      walk(bufcycle.backward, 2)
      edit("explorer")
      vim.bo.filetype = "skipme" -- only set after BufEnter
      vim.cmd.buffer("b")
      assert.are.equal("b a d", walk(bufcycle.backward, 2))
    end)

    it("first returns to the interrupted file from a scratch buffer", function()
      open_scratch("scratch")
      assert.are.equal("scratch b a", walk(bufcycle.backward, 2))
      vim.cmd.buffer("scratch")
      assert.are.equal("scratch a b", walk(bufcycle.forward, 2))
    end)

    it("moves on if the interrupted file was deleted meanwhile", function()
      open_scratch("scratch")
      vim.cmd.bwipeout("b")
      assert.are.equal("scratch a d", walk(bufcycle.backward, 2))
    end)

    it("ends when a file is opened from a scratch buffer", function()
      open_scratch("scratch")
      edit("e")
      assert.are.equal("e b d c a e", walk(bufcycle.backward, 5))
      assert.are.equal("e a c d b e", walk(bufcycle.forward, 5))
    end)

    it("ends when briefly visiting another file", function()
      edit("e")
      vim.cmd.buffer("b")
      assert.are.equal("b e d c a b", walk(bufcycle.backward, 5))
      assert.are.equal("b a c d e b", walk(bufcycle.forward, 5))
    end)
  end)
end)
