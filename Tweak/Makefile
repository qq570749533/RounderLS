INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = RounderLS
$(TWEAK_NAME)_FILES = RounderLS.m
$(TWEAK_NAME)_CFLAGS = -fobjc-arc -Os -fno-stack-protector
$(TWEAK_NAME)_FRAMEWORKS = UIKit QuartzCore
# 去掉本地符号表、丢弃未引用代码段；不硬链接 substrate 框架——挂钩函数运行时 dlsym 解析（见 RounderLS.m RLMSHook）
$(TWEAK_NAME)_LDFLAGS = -Wl,-x -Wl,-dead_strip

include $(THEOS_MAKE_PATH)/tweak.mk
