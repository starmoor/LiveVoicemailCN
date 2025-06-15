THEOS_PACKAGE_SCHEME ?= roothide
TARGET := iphone:clang:16.5:15.0

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
ARCHS = arm64 arm64e
else
ARCHS = arm64e
endif

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LVMGate LVMCore

LVMGate_FILES = \
	src/Hooks/LVMGate.x \
	src/Common/LVMGateHook.m
LVMGate_CFLAGS = -fobjc-arc -Wall -Isrc -Isrc/Common
LVMGate_FRAMEWORKS = Foundation

LVMCore_FILES = \
	src/Hooks/LVMCore.x \
	src/Common/LVMGateHook.m
LVMCore_CFLAGS = -fobjc-arc -Wall -Isrc -Isrc/Common
LVMCore_FRAMEWORKS = Foundation

include $(THEOS_MAKE_PATH)/tweak.mk
