# Connect IQ apps for Garmin watches. Usage: make check|build|test|run|package|screens [APP=rally]
SDK    ?= $(HOME)/.Garmin/ConnectIQ/Sdks/connectiq-sdk-lin-9.3.1-2026-12-07-7ab200325
KEY    ?= $(HOME)/.Garmin/developer_key.der
DEVICE ?= fr965
APP    ?= rally
# Version comes from the latest git tag of the app, e.g. rally-v0.2.0
VERSION ?= $(shell git describe --tags --match '$(APP)-v*' --dirty 2>/dev/null | sed 's/^$(APP)-v//' || echo dev)
VERSION := $(if $(VERSION),$(VERSION),dev)

MC = $(SDK)/bin/monkeyc -f $(APP)/monkey.jungle -y $(KEY) -l 2

.PHONY: build test stress run package clean screens anims version check

# The app shows its version and the newest changelog lines ("What's new"): write them into a generated
# source file (git ignored) before each build.
version:
	@python3 tools/gen_version.py "$(APP)" "$(VERSION)"

build: version
	@mkdir -p $(APP)/bin
	$(MC) -d $(DEVICE) -o $(APP)/bin/$(APP).prg -w
	@echo "$(DEVICE): $$(stat -c %s $(APP)/bin/$(APP).prg) bytes (debug build, the store build is about half)"

# Static checks, no SDK needed: valid XML, no duplicate string ids, the same ids in every language.
check:
	@python3 tools/check_resources.py $(APP)

test: version check
	@mkdir -p $(APP)/bin
	$(MC) -d $(DEVICE) -o $(APP)/bin/$(APP)-test.prg --unit-test
	$(SDK)/bin/monkeydo $(APP)/bin/$(APP)-test.prg $(DEVICE) -t

# The real app plays by itself with random presses. Needs a running simulator. Must end with "STRESS end".
stress: version
	@mkdir -p $(APP)/bin
	@sed 's/^base.excludeAnnotations = .*/base.excludeAnnotations = normal;screens;anims/' $(APP)/monkey.jungle > $(APP)/stress.jungle
	$(SDK)/bin/monkeyc -f $(APP)/stress.jungle -y $(KEY) -l 2 -d $(DEVICE) -o $(APP)/bin/$(APP)-stress.prg
	timeout 120 $(SDK)/bin/monkeydo $(APP)/bin/$(APP)-stress.prg $(DEVICE) 2>&1 | tee $(APP)/bin/stress.log
	@grep -q 'STRESS end' $(APP)/bin/stress.log

# Needs a running simulator: $(SDK)/bin/connectiq
run: build
	$(SDK)/bin/monkeydo $(APP)/bin/$(APP).prg $(DEVICE)

# Store package (.iq) for Connect IQ upload or sideload
package: version
	@mkdir -p dist
	$(MC) -e -r -o dist/$(APP)-$(VERSION).iq
	@echo "dist/$(APP)-$(VERSION).iq"

clean:
	rm -rf */bin dist

# Store screenshots: screens build + simulator on its own X display (close any open simulator first)
screens: version
	@mkdir -p $(APP)/bin
	$(SDK)/bin/monkeyc -f $(APP)/screens.jungle -y $(KEY) -l 2 -d $(DEVICE) -o $(APP)/bin/$(APP)-screens.prg -w
	SDK=$(SDK) tools/screens.sh $(APP)/bin/$(APP)-screens.prg $(DEVICE) $(APP)/store/screens

# README GIFs of the win animations and a score screen per sport: $(APP)/docs/anims
anims: version
	@mkdir -p $(APP)/bin
	$(SDK)/bin/monkeyc -f $(APP)/anims.jungle -y $(KEY) -l 2 -d $(DEVICE) -o $(APP)/bin/$(APP)-anims.prg -w
	SDK=$(SDK) tools/anims.sh $(APP)/bin/$(APP)-anims.prg $(DEVICE) $(APP)/docs/anims
