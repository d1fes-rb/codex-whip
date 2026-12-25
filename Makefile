APP := CxWhip.app
BIN := $(APP)/Contents/MacOS/CxWhip
INSTALL_APP := $(HOME)/Applications/CxWhip.app
SOURCES := $(wildcard Sources/*.swift)
SWIFTC := swiftc -swift-version 5 -O -warnings-as-errors -framework AppKit -framework QuartzCore

.PHONY: all build test install uninstall gif run clean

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
	@mkdir -p $(HOME)/Applications $(HOME)/.local/bin
	rm -rf $(INSTALL_APP)
	cp -R $(APP) $(INSTALL_APP)
	ln -sf $(INSTALL_APP)/Contents/MacOS/CxWhip $(HOME)/.local/bin/cxwhip

uninstall:
	@pkill -x CxWhip || true
	rm -f $(HOME)/Library/LaunchAgents/local.cxwhip.plist
	rm -f $(HOME)/.local/bin/cxwhip
	rm -rf $(INSTALL_APP)

gif: build
	@rm -rf /tmp/cxwhip_gif_frames && mkdir -p /tmp/cxwhip_gif_frames docs/previews
	$(BIN) --render-gif-frames /tmp/cxwhip_gif_frames
	ffmpeg -y -framerate 16 -i /tmp/cxwhip_gif_frames/frame_%04d.png -vf "fps=16,split[s0][s1];[s0]palettegen=max_colors=128:stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=3" docs/previews/demo.gif
	@rm -rf /tmp/cxwhip_gif_frames

run: build
	open $(APP)

clean:
	rm -rf $(APP)
