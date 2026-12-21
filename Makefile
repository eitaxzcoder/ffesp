THEOS ?= $(HOME)/theos
TARGET := iphone:clang:12.0:12.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

LIBRARY_NAME := ffesp

ffesp_FILES := ffesp.mm
ffesp_CFLAGS := -fobjc-arc -std=c++17 -O2 -Wno-unused-function
ffesp_FRAMEWORKS := UIKit QuartzCore CoreGraphics
ffesp_LDFLAGS := -Wl,-install_name,@executable_path/ffesp.dylib

include $(THEOS_MAKE_PATH)/library.mk
