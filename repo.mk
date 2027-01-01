# blood_lab-specific settings for the standard Blood Makefile.
# One program: hlab, the server and the command line. Its screens are the happ in services/blood_lab/happs2, which hnav draws.
NAME     := hlab
CONTRACT := blood_lab
DIR      := server
PKG      := lab
# The root package of the program (bin/): the server package is a library under it.
ROOT     := lab_bin
BIN      := $(or $(PATH_BIN),$(HOME)/hero/bin)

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
