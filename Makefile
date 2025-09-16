APP_NAME=StayAwakeOneShot
BUNDLE_ID=com.example.stayawakeoneshot
BUILD_DIR=$(PWD)/build
APP_DIR=$(BUILD_DIR)/$(APP_NAME).app
CONTENTS_DIR=$(APP_DIR)/Contents
MACOS_DIR=$(CONTENTS_DIR)/MacOS
RESOURCES_DIR=$(CONTENTS_DIR)/Resources
INFO_PLIST=$(CONTENTS_DIR)/Info.plist
ICON_FILE=$(RESOURCES_DIR)/AppIcon.icns

SWIFT_SOURCES=$(shell find Sources -name '*.swift')
SWIFT_FLAGS=-O -sdk $(shell xcrun --sdk macosx --show-sdk-path) -framework AppKit -framework Cocoa -framework IOKit -framework ApplicationServices
PLISTBUDDY=/usr/libexec/PlistBuddy

all: app

app: $(APP_DIR)/Contents/MacOS/$(APP_NAME)
	@echo Built $(APP_DIR)

$(APP_DIR)/Contents/MacOS/$(APP_NAME): $(SWIFT_SOURCES) $(INFO_PLIST) $(ICON_FILE)
	mkdir -p $(MACOS_DIR) $(RESOURCES_DIR)
	xcrun swiftc $(SWIFT_FLAGS) -o $(MACOS_DIR)/$(APP_NAME) $(SWIFT_SOURCES)
	touch $(APP_DIR)/PkgInfo

$(INFO_PLIST): Info.plist
	mkdir -p $(CONTENTS_DIR)
	cp Info.plist $(INFO_PLIST)
	$(PLISTBUDDY) -c "Set :CFBundleExecutable $(APP_NAME)" $(INFO_PLIST)
	$(PLISTBUDDY) -c "Set :CFBundleIdentifier $(BUNDLE_ID)" $(INFO_PLIST)
	$(PLISTBUDDY) -c "Set :CFBundleName $(APP_NAME)" $(INFO_PLIST)

$(ICON_FILE): Assets/AppIcon.icns
	mkdir -p $(RESOURCES_DIR)
	cp Assets/AppIcon.icns $(ICON_FILE)

run: app
	open $(APP_DIR)

clean:
	rm -rf $(BUILD_DIR)

.PHONY: all app run clean
