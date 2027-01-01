# blood_lab-specific settings for the standard Blood Makefile.
# Two programs: hlab (the server and the command line, in server/) and hlab_ui (the window only, in ui/).
NAME     := hlab
CONTRACT := blood_lab
DIR      := server
PKG      := lab
# The root package of the program (bin/): the server package is a library under it.
ROOT     := lab_bin
BIN      := $(or $(PATH_BIN),$(HOME)/hero/bin)

##@ Window (PoraUI)
.PHONY: ui install-ui
ui: libs ## Build the window hlab_ui in target/ (it never starts the server)
	@mkdir -p target
	@$(BLOOD_LIB)/scripts/build_window.py lab_ui.main target/hlab_ui.new && mv -f target/hlab_ui.new target/hlab_ui

# The build farm makes `release` and then this one, and takes the programs that stand in target/.
.PHONY: app
app: ui

# `make install` puts both programs in $(BIN).
install: install-ui

install-ui: ui ## Build and install hlab_ui into $(BIN)
	@mkdir -p $(BIN) && cp target/hlab_ui $(BIN)/hlab_ui.new && mv -f $(BIN)/hlab_ui.new $(BIN)/hlab_ui

##@ Screens
.PHONY: check-screens test-screens
check-screens: ## Check the screens for hnav
	@$(BIN)/hnav --check services/blood_lab/happs2/lab

test-screens: ## Use the screens, off the screen of the user, on the hlab that runs here
	@python3 integration_test/screen_test.py

##@ Documentation
.PHONY: docs-check docs-build
docs-check: ## Verify chapter order for the Blood Lab manual
	@$(BIN)/hdocs check docs/blood_lab_manual

docs-build: ## Build the Blood Lab manual (PDF and ebook) in strict mode
	@$(BIN)/hdocs build docs/blood_lab_manual --strict
