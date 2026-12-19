test:
	nvim --headless -u tests/minimal_init.lua \
		-c "PlenaryBustedDirectory tests/ {minimal_init='tests/minimal_init.lua'}"

.PHONY: test

# Check syntax on commit and run the tests on push. Once per clone.
hooks:
	git config core.hooksPath .githooks

.PHONY: hooks
