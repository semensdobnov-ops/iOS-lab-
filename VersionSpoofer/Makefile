ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard Preferences

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = IOSLabVersionSpoofer
IOSLabVersionSpoofer_FILES = Tweak.x
IOSLabVersionSpoofer_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
IOSLabVersionSpoofer_FRAMEWORKS = Foundation UIKit
IOSLabVersionSpoofer_LIBRARIES = substrate

include $(THEOS_MAKE_PATH)/tweak.mk
