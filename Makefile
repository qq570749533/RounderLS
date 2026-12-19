export ARCHS = arm64 arm64e
export TARGET = iphone:clang:16.5:15.0

include $(THEOS)/makefiles/common.mk

SUBPROJECTS += Tweak Prefs

include $(THEOS_MAKE_PATH)/aggregate.mk
