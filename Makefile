PATCHES := caps-compose-swap suspend-instant-wake power-button-menu

.PHONY: help all revert $(PATCHES)
.DEFAULT_GOAL := help

help:
	@echo "make all        apply every patch"
	@echo "make revert     revert every patch"
	@echo ""
	@for p in $(PATCHES); do echo "make $$p"; done
	@echo ""
	@echo "add REVERT=1 to undo one, e.g. make power-button-menu REVERT=1"

all:
	@for p in $(PATCHES); do $(MAKE) --no-print-directory -C $$p apply; done

revert:
	@for p in $(PATCHES); do $(MAKE) --no-print-directory -C $$p revert; done

$(PATCHES):
	@$(MAKE) --no-print-directory -C $@ $(if $(REVERT),revert,apply)
