# bufcycle.nvim

bufcycle.nvim is a simple plugin for switching between your most recently
visited files. It provides the following functions:

- `backward` goes to the previously visited file. Call it repeatedly to go
  further back.
- `forward` goes the other way, towards the file you started from. From the most
  recently visited file, it wraps around to the least recently visited one.
- `return_to_last_bufcycle_start` returns to the file where you last started
  cycling.

Compared to the alternatives:

- `:bprev`/`:bnext` go through buffers in the order they were created, rather
  than the order in which you visited them.
- `<C-o>`/`<C-i>` go through individual cursor positions, so it can take many
  jumps within one file to reach another.

Only regular files are cycled to. This makes the plugin particularly useful in
combination with file explorer plugins such as
[dirvish](https://github.com/justinmk/vim-dirvish) or
[oil](https://github.com/stevearc/oil.nvim), which create temporary buffers that
a user would typically need to skip when switching between buffers. Further
buffers can be excluded via a user-defined `skip` function.

## Prerequisites

- Neovim

## Installation

### Using [lazy-nvim](https://github.com/folke/lazy.nvim)

Add the following to your `lua/plugins.lua` file, adjust as needed

```lua
{
  'pacidic/bufcycle.nvim',
  config = function()
    local bufcycle = require("bufcycle")

    bufcycle.setup({
      skip = function(bufnr)
        return vim.bo[bufnr].filetype == 'dirvish'
      end,
      enable_bounded_buffer_iteration = true,
    })

    vim.keymap.set("n", '<C-n>', bufcycle.forward)
    vim.keymap.set("n", '<C-p>', bufcycle.backward)
    vim.keymap.set("n", '<C-l>', bufcycle.return_to_last_bufcycle_start)
  end,
}
```

### Using [rocks.nvim](https://github.com/nvim-neorocks/rocks.nvim)

Make sure the following lines are listed somewhere in the `[plugins]` section in the `rocks.toml` file

```
"rocks-git.nvim" = "scm"
"bufcycle.nvim" = { git = "pacidic/bufcycle.nvim" }
```

Create a `plugins/bufcycle.lua` file containing e.g.

```lua
local bufcycle = require("bufcycle")

bufcycle.setup({
  skip = function(bufnr)
    return vim.bo[bufnr].filetype == 'dirvish'
  end,
  enable_bounded_buffer_iteration = true,
})

vim.keymap.set("n", '<C-n>', bufcycle.forward)
vim.keymap.set("n", '<C-p>', bufcycle.backward)
vim.keymap.set("n", '<C-l>', bufcycle.return_to_last_bufcycle_start)
```

## Configuration

### Key bindings

bufcycle.nvim does not provide any default key bindings. Instead, its functions
should be bound to suitable key combinations by the user, e.g.

```lua
local bufcycle = require("bufcycle")

bufcycle.setup()

vim.keymap.set("n", '<C-n>', bufcycle.forward)
vim.keymap.set("n", '<C-p>', bufcycle.backward)
vim.keymap.set("n", '<C-l>', bufcycle.return_to_last_bufcycle_start)
```

`setup` must be called for the plugin to work, as this is when it starts to
record visited files.

### Skipping buffers

An optional `skip` function may be provided via `setup`. It is called with a
buffer number, and should return `true` if that buffer should not be cycled to:

```lua
bufcycle.setup({
  skip = function(bufnr)
    return vim.bo[bufnr].filetype == 'gitcommit'
  end,
})
```

The function is called for each visited buffer when cycling, so it should be
fast. Use the `bufnr` argument rather than the current buffer, as they are
usually not the same.

### Bounded iteration

By default, cycling wraps around at either end of the history. To stop there
instead, set `enable_bounded_buffer_iteration`:

```lua
bufcycle.setup({ enable_bounded_buffer_iteration = true })
```

## Behaviour

### Order

Files are ordered by when they were last visited, and each file is listed once.
For example, after opening `a`, `b`, `c` and `d`:

| Action     | Current file |
| ---------- | ------------ |
| `backward` | `c`          |
| `backward` | `b`          |
| `forward`  | `c`          |
| `backward` | `b`          |
| `backward` | `a`          |
| `backward` | `d`          |

As the last step shows, cycling wraps around at either end, unless
`enable_bounded_buffer_iteration` is set. Cycling can be started in either
direction: calling `forward` first goes from `d` to `a`.

The history is shared between all windows, and is not saved when closing Neovim.

### When cycling ends

The order remains fixed while cycling. Cycling ends when another file is entered
by any means other than `forward` or `backward`, e.g. `:edit`, `<C-o>`,
`return_to_last_bufcycle_start`, or moving to a window that shows a different
file. There is no timeout.

Only the file at which cycling ended then counts as visited, not the ones that
were passed through. In the example above, going back from `d` to `b` and then
opening `e` means that `backward` goes to `b`, `d`, `c` and `a`, in that order.

### Which buffers are included

A buffer is cycled to if it

- is listed (see `:help 'buflisted'`), which excludes deleted buffers,
- has an empty `buftype`, which excludes e.g. scratch, quickfix, help and
  terminal buffers, and
- is not excluded by the `skip` function.

Visiting any other buffer, such as a file explorer, does not end cycling. When
calling `backward` or `forward` from there, the first call returns to the file
you came from, and the next one moves on.

### Unsaved changes

If Neovim refuses to leave the current buffer, e.g. due to unsaved changes when
`'hidden'` is off, an error is shown and the position in the history is kept.

## Running the tests

The tests require `nvim` to be on the `PATH`, and [LuaRocks](https://luarocks.org)
with Lua 5.1 or LuaJIT, including its headers and a C compiler:

```sh
make test
```

The first run installs [busted](https://github.com/lunarmodules/busted) and
[nlua](https://github.com/mfussenegger/nlua) to `~/.luarocks`.
