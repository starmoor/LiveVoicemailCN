THEOS_PACKAGE_SCHEME ?= roothide
TARGET := iphone:clang:16.5:15.0

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
ARCHS = arm64 arm64e
else
ARCHS = arm64e
endif

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LVMGate LVMCore LVMASR

LVMGate_FILES = \
	src/Hooks/LVMGate.x \
	src/Common/LVMGateHook.m
LVMGate_CFLAGS = -fobjc-arc -Wall -Wextra -Isrc -Isrc/Common
LVMGate_FRAMEWORKS = Foundation

LVMCore_FILES = \
	src/Hooks/LVMCore.x \
	src/Common/LVMGateHook.m \
	src/Common/LVMLocaleHelper.m
LVMCore_CFLAGS = -fobjc-arc -Wall -Wextra -Isrc -Isrc/Common
LVMCore_FRAMEWORKS = Foundation

LVMASR_FILES = \
	src/Hooks/LVMASR.x \
	src/Common/LVMASRHelper.m \
	src/Common/LVMLocaleHelper.m
LVMASR_CFLAGS = -fobjc-arc -Wall -Wextra -Isrc -Isrc/Common
LVMASR_FRAMEWORKS = Foundation

include $(THEOS_MAKE_PATH)/tweak.mk

before-package::
	sed -e 's/^Package: com\.starmoor\.livevoicemailcn$$/Package: com.starmoor.livevoicemailcn.$(THEOS_PACKAGE_SCHEME)/' \
	    -e 's/^Name: Live Voicemail for Chinese$$/Name: Live Voicemail for Chinese ($(THEOS_PACKAGE_SCHEME))/' \
	    "$(THEOS_STAGING_DIR)/DEBIAN/control" > "$(THEOS_STAGING_DIR)/DEBIAN/control.tmp" \
	  && mv "$(THEOS_STAGING_DIR)/DEBIAN/control.tmp" "$(THEOS_STAGING_DIR)/DEBIAN/control"
