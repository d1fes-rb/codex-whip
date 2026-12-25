APP := CxWhip.app
BIN := $(APP)/Contents/MacOS/CxWhip
SOURCES := $(wildcard Sources/*.swift)
SWIFTC := swiftc -swift-version 5 -O -warnings-as-errors -framework AppKit -framework QuartzCore

.PHONY: all build test install uninstall run clean

all: build

build: $(BIN)

$(BIN): $(SOURCES) Info.plist Makefile
	@mkdir -p $(APP)/Contents/MacOS
	cp Info.plist $(APP)/Contents/Info.plist
	$(SWIFTC) $(SOURCES) -o $(BIN)
	codesign --force --sign - $(APP)

test: build
	$(BIN) --test

install: build
	@mkdir -p $(HOME)/.local/bin
	ln -sf $(CURDIR)/$(BIN) $(HOME)/.local/bin/cxwhip

uninstall:
	@pkill -x CxWhip || true
	rm -f $(HOME)/.local/bin/cxwhip

run: build
	open $(APP)

clean:
	rm -rf $(APP)
