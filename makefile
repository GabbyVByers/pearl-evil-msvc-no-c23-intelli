
#  make clean            remove debug and release outputs
#  make build debug      compile build/debug/app.exe
#  make build release    compile build/release/app.exe
#  make run debug        run the existing debug executable
#  make run release      run the existing release executable
#  make start debug      clean, build debug, run debug
#  make start release    clean, build release, run release

USAGE  := usage: make clean | make {build|run|start} {debug|release}
CONFIG := $(filter debug release,$(MAKECMDGOALS))
ifneq ($(words $(CONFIG)),$(if $(filter build run start,$(MAKECMDGOALS)),1,0))
$(error $(USAGE))
endif

SDK := $(subst \,/,$(VULKAN_SDK))

ifneq ($(filter build start,$(MAKECMDGOALS)),)
  ifeq ($(strip $(SDK)),)
    $(error VULKAN_SDK is not set. Install the Vulkan SDK with its SDL3 component from https://vulkan.lunarg.com/sdk/home, then reopen the terminal or Visual Studio)
  endif
  SDK_MISSING := $(shell for f in Include/SDL3/SDL.h Lib/SDL3.lib Bin/SDL3.dll; do test -f "$(SDK)/$$f" || echo "$$f"; done)
  ifneq ($(SDK_MISSING),)
    $(error SDL3 not found in the Vulkan SDK at "$(SDK)" (missing: $(SDK_MISSING)). Add the SDL3 component with the SDK's maintenancetool.exe)
  endif
endif

find_files = $(foreach p,$(filter-out build,$(wildcard $1*)),$(filter $2,$p) $(call find_files,$p/,$2))

SRCS        := $(sort $(call find_files,,%.c))
HEADERS     := $(sort $(call find_files,,%.h))
HEADER_DIRS := $(sort ./ $(dir $(HEADERS)))

OUT_DIR := build/$(CONFIG)
EXE     := $(OUT_DIR)/app.exe
DLL     := $(OUT_DIR)/SDL3.dll
OBJS    := $(SRCS:%.c=$(OUT_DIR)/%.o)

CC       := gcc
CPPFLAGS := $(foreach d,$(HEADER_DIRS),-iquote $d) -isystem "$(SDK)/Include"
CFLAGS   := -std=c23 -Wall -Wextra -Wpedantic
LDFLAGS  :=
LDLIBS   := "$(SDK)/Lib/SDL3.lib"

CPPFLAGS_debug := -DDEBUG
CFLAGS_debug   := -O0 -g3
LDFLAGS_debug  :=

CPPFLAGS_release := -DNDEBUG
CFLAGS_release   := -O2
LDFLAGS_release  := -s

MAKEFLAGS += --no-print-directory

.DELETE_ON_ERROR:
.DEFAULT_GOAL := help
.PHONY: help clean build run start debug release FORCE

help:
	@echo "$(USAGE)"

clean:
	rm -rf build/debug/* build/release/*

build: $(EXE) $(DLL)
	@echo "$(EXE) is up to date"

run:
	@test -f $(EXE) || { echo "$(EXE) not found; run: make build $(CONFIG)"; exit 1; }
	@./$(EXE)

start:
	@$(MAKE) clean
	@$(MAKE) build $(CONFIG)
	@$(MAKE) run $(CONFIG)

debug release:
	@:

$(EXE): $(OBJS) $(OUT_DIR)/sources.txt
	$(CC) $(LDFLAGS) $(LDFLAGS_$(CONFIG)) -o $@ $(OBJS) $(LDLIBS)

$(DLL): $(OUT_DIR)/sdk.txt
	cp "$(SDK)/Bin/SDL3.dll" $@

$(OUT_DIR)/%.o: %.c makefile $(OUT_DIR)/sdk.txt
	@mkdir -p $(@D)
	$(CC) $(CPPFLAGS) $(CPPFLAGS_$(CONFIG)) $(CFLAGS) $(CFLAGS_$(CONFIG)) -MMD -MP -c -o $@ $<

$(OUT_DIR)/sources.txt: CONTENT := $(SRCS)
$(OUT_DIR)/sdk.txt: CONTENT := $(SDK)
$(OUT_DIR)/sources.txt $(OUT_DIR)/sdk.txt: FORCE
	@mkdir -p $(@D)
	@test "$$(cat $@ 2>/dev/null)" = "$(CONTENT)" || echo "$(CONTENT)" > $@

-include $(OBJS:.o=.d)

