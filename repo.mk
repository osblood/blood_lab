# blood_lab-specific settings for the standard Blood Makefile.
NAME := blood_lab
DIR  := cli
PKG  := lab
BIN  := $(HOME)/.local/bin

##@ Desktop UI (PoraUI)
.PHONY: app install-app
app: libs ## Build the native PoraUI desktop console in target/blood_lab_app
	@mkdir -p target
	@$(BLOOD) build lab_app.main -o target/blood_lab_app.new && mv -f target/blood_lab_app.new target/blood_lab_app

install-app: app ## Build and install blood_lab_app into $(BIN)
	@mkdir -p $(BIN) && cp target/blood_lab_app $(BIN)/blood_lab_app.new && mv -f $(BIN)/blood_lab_app.new $(BIN)/blood_lab_app
