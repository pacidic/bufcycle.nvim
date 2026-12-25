rockspec_format = '3.0'
package = 'bufcycle.nvim'
version = 'scm-1'

description = {
  license = 'MIT',
}

test_dependencies = {
  'lua >= 5.1',
  'busted',
  'nlua',
}

-- Not of type 'busted', since its launcher may use a Lua version other than 5.1.
-- As we already use nlua, --ignore-lua prevents busted from restarting itself with it.
test = {
  type = 'command',
  command = [[nlua -e "arg = { '--ignore-lua' } require('busted.runner')({ standalone = false })"]],
}

source = {
  url = 'git+https://github.com/pacidic/' .. package
}

build = {
  type = 'builtin',
}

