APP := CxWhip.app
BIN := $(APP)/Contents/MacOS/CxWhip
INSTALL_APP := $(HOME)/Applications/CxWhip.app
SOURCES := $(wildcard Sources/*.swift)
FRAMEWORKS := -framework AppKit -framework QuartzCore
SWIFTC := swiftc -swift-version 5 -O -warnings-as-errors $(FRAMEWORKS)

.PHONY: all build universal release-zip test install uninstall gif run clean

all: build

build: $(BIN)

$(BIN): $(SOURCES) Info.plist Makefile
	@mkdir -p $(APP)/Contents/MacOS
	cp Info.plist $(APP)/Contents/Info.plist
	$(SWIFTC) $(SOURCES) -o $(BIN)
	codesign --force --sign - $(APP)

universal: $(SOURCES) Info.plist Makefile
	@mkdir -p $(APP)/Contents/MacOS dist
	cp Info.plist $(APP)/Contents/Info.plist
	swiftc -swift-version 5 -O -warnings-as-errors -target arm64-apple-macos12.0 $(FRAMEWORKS) $(SOURCES) -o dist/CxWhip-arm64
	swiftc -swift-version 5 -O -warnings-as-errors -target x86_64-apple-macos12.0 $(FRAMEWORKS) $(SOURCES) -o dist/CxWhip-x86_64
	lipo -create dist/CxWhip-arm64 dist/CxWhip-x86_64 -output $(BIN)
	rm -f dist/CxWhip-arm64 dist/CxWhip-x86_64
	codesign --force --sign - $(APP)

release-zip: universal
	@mkdir -p dist
	rm -f dist/CxWhip-macOS.zip
	ditto -c -k --sequesterRsrc --keepParent $(APP) dist/CxWhip-macOS.zip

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
	ffmpeg -y -framerate 12 -i /tmp/cxwhip_gif_frames/frame_%04d.png -vf "fps=12,split[s0][s1];[s0]palettegen=max_colors=64:stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=2" docs/previews/demo.gif
	@rm -rf /tmp/cxwhip_gif_frames

run: build
	open $(APP)

clean:
	rm -rf $(APP) dist
