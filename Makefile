# nlua requires Lua 5.1
LUAROCKS = luarocks --lua-version 5.1

# The path is set up for nlua, which busted looks up on the PATH. After running the tests,
# nlua reads from stdin unless it is a terminal, which would hang if stdin is an open pipe.
.PHONY: test
test:
	@eval "$$($(LUAROCKS) path)" && $(LUAROCKS) test --local </dev/null
