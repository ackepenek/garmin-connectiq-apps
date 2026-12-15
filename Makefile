# Connect IQ apps for Forerunner 965. Usage: make build|test|run|package|screens [APP=rally]
SDK    ?= $(HOME)/.Garmin/ConnectIQ/Sdks/connectiq-sdk-lin-9.3.1-2026-12-07-7ab200325
KEY    ?= $(HOME)/.Garmin/developer_key.der
DEVICE ?= fr965
APP    ?= rally
# Version comes from the latest git tag of the app, e.g. rally-v0.2.0
VERSION ?= $(shell git describe --tags --match '$(APP)-v*' --dirty 2>/dev/null | sed 's/^$(APP)-v//' || echo dev)
VERSION := $(if $(VERSION),$(VERSION),dev)

MC = $(SDK)/bin/monkeyc -f $(APP)/monkey.jungle -y $(KEY) -l 2

.PHONY: build test run package clean screens
build:
	@mkdir -p $(APP)/bin
	$(MC) -d $(DEVICE) -o $(APP)/bin/$(APP).prg -w

test:
	@mkdir -p $(APP)/bin
	$(MC) -d $(DEVICE) -o $(APP)/bin/$(APP)-test.prg --unit-test
	$(SDK)/bin/monkeydo $(APP)/bin/$(APP)-test.prg $(DEVICE) -t

# Needs a running simulator: $(SDK)/bin/connectiq
run: build
	$(SDK)/bin/monkeydo $(APP)/bin/$(APP).prg $(DEVICE)

# Store package (.iq) for Connect IQ upload or sideload
package:
	@mkdir -p dist
	$(MC) -e -r -o dist/$(APP)-$(VERSION).iq
	@echo "dist/$(APP)-$(VERSION).iq"

clean:
	rm -rf */bin dist

# Store screenshots: screens build + simulator on its own X display (close any open simulator first)
screens:
	@mkdir -p $(APP)/bin
	$(SDK)/bin/monkeyc -f $(APP)/screens.jungle -y $(KEY) -l 2 -d $(DEVICE) -o $(APP)/bin/$(APP)-screens.prg -w
	SDK=$(SDK) tools/screens.sh $(APP)/bin/$(APP)-screens.prg $(DEVICE) $(APP)/store/screens
