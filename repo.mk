# blood_lab-specific settings for the standard Blood Makefile.
NAME     := hlab
CONTRACT := blood_lab
DIR      := cli
PKG      := lab
BIN      := $(or $(PATH_BIN),$(HOME)/hero/bin)

##@ Desktop UI (PoraUI)
.PHONY: app install-app
app: libs ## Build the native PoraUI desktop console in target/hlab_app
	@mkdir -p target
	@$(BLOOD) build lab_app.main -o target/hlab_app.new && mv -f target/hlab_app.new target/hlab_app

# `make install` puts both there.
install: install-app

install-app: app ## Build and install hlab_app into $(BIN)
	@mkdir -p $(BIN) && cp target/hlab_app $(BIN)/hlab_app.new && mv -f $(BIN)/hlab_app.new $(BIN)/hlab_app
