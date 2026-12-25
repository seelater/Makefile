# Commands:
#   make              - release build (-O3)
#   make BUILD=debug  - debug build (-g3 -O0 + Sanitizers)
#   make run          - build and run
#   make clean        - remove build directory
#   make info         - print build variables
#   make -j$(nproc)   - parallel build
#	make valgrind	  - memory leak check
#	make gdb  
#   make docs         - generate documentation (Doxygen + Graphviz)

.NOTPARALLEL: clean valgrind gdb docs
.PHONY: all clean run valgrind gdb info check_sources sync_assets docs

TARGET := app

# External libraries from deps/ (supports .a, .so and header-only)
# Folder name must match the library name (e.g. deps/raylib -> libraylib.a)
# Example: LIBS_LIST := raylib box2d stb cglm
LIBS_LIST := 

# System libraries or extra library flags (e.g. -lpthread -lGL)
SYS_LIBS  := -lm 

# Project directories
SRC_DIR    := src
INC_DIR    := include
DEPS_DIR   := deps
ASSETS_DIR := assets
BUILD_DIR  := build
DOCS_DIR   := $(BUILD_DIR)/docs

# Documentation
DOXYGEN    := doxygen
DOT        := dot
DOXYFILE   := Doxyfile

# Build mode (release | debug)
BUILD ?= release

# o2->o3
ifeq ($(BUILD),debug)
  OUT_DIR  := $(BUILD_DIR)/debug
  OPT_FLAG := -g3 -O0 -DDEBUG -fsanitize=address,undefined
  LD_SANIT := -fsanitize=address,undefined
else ifeq ($(BUILD),valgrind)
  OUT_DIR  := $(BUILD_DIR)/valgrind
  OPT_FLAG := -g3 -O0 -DDEBUG
  LD_SANIT :=
else ifeq ($(BUILD),release)
  OUT_DIR  := $(BUILD_DIR)/release
  OPT_FLAG := -O3 -DNDEBUG
  LD_SANIT :=
else
  $(error Unknown BUILD mode '$(BUILD)'. Use 'release', 'debug', or 'valgrind')
endif

OBJ_DIR := $(OUT_DIR)/obj
BIN     := $(OUT_DIR)/$(TARGET)

# Auto-configure libraries (compiled vs header-only)
COMPILED_LIBS := $(foreach lib,$(LIBS_LIST),$(if $(wildcard $(DEPS_DIR)/$(lib)/lib/.),$(lib)))
HEADER_LIBS   := $(filter-out $(COMPILED_LIBS),$(LIBS_LIST))

EXT_INCS := $(foreach lib,$(LIBS_LIST), \
              $(if $(wildcard $(DEPS_DIR)/$(lib)/include/.),-I$(DEPS_DIR)/$(lib)/include) \
              -I$(DEPS_DIR)/$(lib))

EXT_LDFLAGS   := $(foreach lib,$(COMPILED_LIBS),-L$(DEPS_DIR)/$(lib)/lib -Wl,-rpath,'$$ORIGIN/../../$(DEPS_DIR)/$(lib)/lib')
EXT_LDLIBS    := $(foreach lib,$(COMPILED_LIBS),-l$(lib))
EXT_LIB_FILES := $(foreach lib,$(COMPILED_LIBS),$(wildcard $(DEPS_DIR)/$(lib)/lib/*.a $(DEPS_DIR)/$(lib)/lib/*.so))

# Compiler and flags
ifeq ($(origin CC),default)
  CC := gcc
endif

STD_FLAG    := -std=c23
WARN_FLAG   := -Wall -Wextra -Wpedantic -Wshadow -Wformat=2 -Wconversion -Wsign-conversion
OMP_FLAG    := -fopenmp
THREAD_FLAG := -pthread

INCS    := -I$(INC_DIR) $(EXT_INCS)
LDFLAGS := $(EXT_LDFLAGS) $(LD_SANIT) $(THREAD_FLAG)
LDLIBS  := $(EXT_LDLIBS) $(SYS_LIBS)

override CFLAGS += $(STD_FLAG) $(WARN_FLAG) $(OPT_FLAG) $(THREAD_FLAG) $(INCS) -MMD -MP

# Recursive file search
rwildcard = $(foreach d,$(wildcard $(1:=/*)),$(call rwildcard,$d,$2) $(filter $(subst *,%,$2),$d))

SRCS   := $(call rwildcard,$(SRC_DIR),*.c)
OBJS   := $(patsubst $(SRC_DIR)/%.c,$(OBJ_DIR)/%.o,$(SRCS))
DEPS   := $(OBJS:.o=.d)
ASSETS := $(call rwildcard,$(ASSETS_DIR),*)

# Build rules
all: check_sources $(BIN) sync_assets

check_sources:
ifeq ($(strip $(SRCS)),)
	$(error No .c files found in '$(SRC_DIR)/')
endif

$(BIN): $(OBJS) $(EXT_LIB_FILES)
	@mkdir -p $(@D)
	$(CC) $(LDFLAGS) -o $@ $(OBJS) $(LDLIBS)
	@echo "[OK] Built: $@"

$(OBJ_DIR)/%.o: $(SRC_DIR)/%.c Makefile
	@mkdir -p $(@D)
	$(CC) $(CFLAGS) -c -o $@ $<

# Sync assets directory cleanly (handles additions, edits, and deletions)
sync_assets: $(BIN)
	@rm -rf $(OUT_DIR)/$(ASSETS_DIR)
	@if [ -d "$(ASSETS_DIR)" ]; then \
		cp -r $(ASSETS_DIR) $(OUT_DIR)/; \
		echo "[ASSETS] Synced $(ASSETS_DIR)/ -> $(OUT_DIR)/$(ASSETS_DIR)/"; \
	fi

run: all
	@cd $(OUT_DIR) && ./$(TARGET)

valgrind:
	@$(MAKE) BUILD=valgrind all
	@cd $(BUILD_DIR)/valgrind && valgrind --leak-check=full --show-leak-kinds=all --track-origins=yes ./$(TARGET)


#@cd $(BUILD_DIR)/debug && OMP_NUM_THREADS=1 ASAN_OPTIONS=detect_leaks=0 gdb -q ./$(TARGET)
gdb:
	@$(MAKE) BUILD=debug all
	@cd $(BUILD_DIR)/debug && ASAN_OPTIONS=detect_leaks=0 gdb -q ./$(TARGET)

docs:
	@command -v $(DOXYGEN) >/dev/null 2>&1 || { echo "[ERR] '$(DOXYGEN)' not found"; exit 1; }
	@command -v $(DOT) >/dev/null 2>&1 || { echo "[ERR] '$(DOT)' not found (install graphviz)"; exit 1; }
	@if [ ! -f "$(DOXYFILE)" ]; then \
		$(DOXYGEN) -g $(DOXYFILE) >/dev/null; \
		printf '\nPROJECT_NAME = "$(TARGET)"\nOUTPUT_DIRECTORY = $(DOCS_DIR)\nINPUT = $(SRC_DIR) $(INC_DIR)\nRECURSIVE = YES\nOPTIMIZE_OUTPUT_FOR_C = YES\nEXTRACT_ALL = YES\nEXTRACT_STATIC = YES\nHAVE_DOT = YES\nCALL_GRAPH = YES\nCALLER_GRAPH = YES\nGENERATE_LATEX = NO\n' >> $(DOXYFILE); \
		echo "[DOCS] Created default $(DOXYFILE)"; \
	fi
	@mkdir -p $(DOCS_DIR)
	@$(DOXYGEN) $(DOXYFILE)
	@echo "[DOCS] Generated: $(DOCS_DIR)/html/index.html"

clean:
	rm -rf $(BUILD_DIR)
	@echo "[CLEAN] Removed $(BUILD_DIR)/"

info:
	@echo "BUILD         : $(BUILD)"
	@echo "CC            : $(CC)"
	@echo "COMPILED_LIBS : $(COMPILED_LIBS)"
	@echo "HEADER_LIBS   : $(HEADER_LIBS)"
	@echo "INCS          : $(INCS)"
	@echo "LDFLAGS       : $(LDFLAGS)"
	@echo "LDLIBS        : $(LDLIBS)"
	@echo "SRCS          : $(SRCS)"
	@echo "ASSETS        : $(ASSETS)"
	@echo "BIN           : $(BIN)"
	@echo "DOCS_DIR      : $(DOCS_DIR)"

# Header dependencies
# Header dependencies
NODEPS := clean info valgrind gdb docs
ifeq (,$(filter $(NODEPS),$(MAKECMDGOALS)))
  -include $(DEPS)
endif

