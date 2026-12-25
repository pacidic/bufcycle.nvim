rockspec_format = '3.0'
package = 'bufcycle.nvim'
version = 'scm-1'

test_dependencies = {
  'lua >= 5.1',
  'busted',
  'nlua',
}

test = {
  type = 'busted',
}

source = {
  url = 'git://github.com/pacidic/' .. package
}

build = {
  type = 'builtin',
}

