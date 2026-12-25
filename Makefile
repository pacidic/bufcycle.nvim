# nlua requires Lua 5.1
LUAROCKS = luarocks --lua-version 5.1

# Sets up the paths needed to run nlua. It may read from stdin after running the tests, which
# would hang if that is an open pipe.
.PHONY: test
test:
	@eval "$$($(LUAROCKS) path)" && $(LUAROCKS) test --local </dev/null
