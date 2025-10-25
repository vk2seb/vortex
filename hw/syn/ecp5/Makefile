ROOT_DIR := $(realpath ../../..)

# For synthesis-only, we don't need the full config.mk
# Just set the essential variables directly
VORTEX_HOME := $(ROOT_DIR)
THIRD_PARTY_DIR := $(VORTEX_HOME)/third_party

# Default to 32-bit if not specified
XLEN ?= 32

SRC_DIR := $(VORTEX_HOME)/hw/syn/ecp5

TOP_LEVEL_ENTITY ?= Vortex
PREFIX ?= build

SCRIPT_DIR := $(VORTEX_HOME)/hw/scripts
RTL_DIR := $(VORTEX_HOME)/hw/rtl

CP = cp -rf
RMDIR = rm -rf
ECHO = @echo

BUILD_DIR := $(PREFIX)_$(TOP_LEVEL_ENTITY)
BIN_DIR := $(BUILD_DIR)/bin

# ECP5 device selection
# Common options: 25k, 45k, 85k
ECP5_DEVICE ?= 85k
ECP5_PACKAGE ?= CABGA381
ECP5_SPEED ?= 6

# Synthesis frequency target (MHz)
FREQ ?= 25

# control RTL debug tracing states
DBG_TRACE_FLAGS += -DDBG_TRACE_PIPELINE
DBG_TRACE_FLAGS += -DDBG_TRACE_MEM
DBG_TRACE_FLAGS += -DDBG_TRACE_CACHE
DBG_TRACE_FLAGS += -DDBG_TRACE_AFU
DBG_TRACE_FLAGS += -DDBG_TRACE_GBAR
DBG_TRACE_FLAGS += -DDBG_TRACE_TCU

# Control logic analyzer monitors
DBG_SCOPE_FLAGS += -DDBG_SCOPE_AFU
DBG_SCOPE_FLAGS += -DDBG_SCOPE_ISSUE
DBG_SCOPE_FLAGS += -DDBG_SCOPE_FETCH
DBG_SCOPE_FLAGS += -DDBG_SCOPE_LSU

ifdef NUM_CORES
# cluster configuration
CONFIGS_1c  := -DNUM_CLUSTERS=1 -DNUM_CORES=1
CONFIGS_2c  := -DNUM_CLUSTERS=1 -DNUM_CORES=2
CONFIGS_4c  := -DNUM_CLUSTERS=1 -DNUM_CORES=4  -DL2_ENABLE
CONFIGS_8c	:= -DNUM_CLUSTERS=1 -DNUM_CORES=8  -DL2_ENABLE
CONFIGS_16c	:= -DNUM_CLUSTERS=1 -DNUM_CORES=16 -DL2_ENABLE
CONFIGS_32c := -DNUM_CLUSTERS=2 -DNUM_CORES=16 -DL2_ENABLE
CONFIGS_64c := -DNUM_CLUSTERS=4 -DNUM_CORES=16 -DL2_ENABLE
CONFIGS += $(CONFIGS_$(NUM_CORES)c)
endif

# include paths
FPU_INCLUDE = -I$(RTL_DIR)/fpu
ifneq (,$(findstring -DFPU_FPNEW, $(CONFIGS)))
	FPU_INCLUDE += -J$(THIRD_PARTY_DIR)/cvfpu/src/common_cells/include -J$(THIRD_PARTY_DIR)/cvfpu/src/common_cells/src -J$(THIRD_PARTY_DIR)/cvfpu/src/fpu_div_sqrt_mvp/hdl -J$(THIRD_PARTY_DIR)/cvfpu/src
endif
RTL_INCLUDE = -I$(RTL_DIR) -I$(RTL_DIR)/libs -I$(RTL_DIR)/interfaces -I$(RTL_DIR)/core -I$(RTL_DIR)/mem -I$(RTL_DIR)/cache
RTL_INCLUDE += $(FPU_INCLUDE)

# Debugging
ifdef DEBUG
	CFLAGS += $(DBG_TRACE_FLAGS)
else
	CFLAGS += -DNDEBUG
endif

# Enable scope analyzer
ifdef SCOPE
	CFLAGS += -DSCOPE $(DBG_SCOPE_FLAGS)
	SCOPE_JSON += $(BUILD_DIR)/scope.json
endif

# Enable perf counters
ifdef PERF
	CFLAGS += -DPERF_ENABLE
endif

CFLAGS += -DSYNTHESIS -DYOSYS
CFLAGS += -DXLEN_$(XLEN)
CFLAGS += $(CONFIGS)
CFLAGS += $(RTL_INCLUDE)

# Disable FPU completely for simplified ECP5 design
CFLAGS += -DEXT_F_DISABLE -DEXT_D_DISABLE

# Build targets
all: clean synth

gen-sources: $(BUILD_DIR)/sources.txt
$(BUILD_DIR)/sources.txt:
	mkdir -p $(BUILD_DIR); cd $(BUILD_DIR); $(SCRIPT_DIR)/gen_sources.sh -P $(CFLAGS) -Csrc -Osources.txt

sv2v: $(BUILD_DIR)/project.v
$(BUILD_DIR)/project.v: gen-sources
	cd $(BUILD_DIR); $(SCRIPT_DIR)/sv2v.sh -t$(TOP_LEVEL_ENTITY) -DNDEBUG -DSYNTHESIS -DYOSYS -DXLEN_$(XLEN) -DEXT_F_DISABLE -DEXT_D_DISABLE -Isrc -oproject.v

synth: $(BUILD_DIR)/synth.json
$(BUILD_DIR)/synth.json: $(BUILD_DIR)/project.v
	cd $(BUILD_DIR); $(SRC_DIR)/synth_ecp5.sh -t$(TOP_LEVEL_ENTITY) -sproject.v -d$(ECP5_DEVICE) -f$(FREQ)

# Generate synthesis report
report: $(BUILD_DIR)/synth.json
	@echo "=== Synthesis Report ==="
	@echo "Check $(BUILD_DIR)/yosys.log for details"
	@echo ""
	@grep -A 50 "Printing statistics" $(BUILD_DIR)/yosys.log || echo "No statistics found"

clean:
	$(RMDIR) $(BUILD_DIR)

.PHONY: all clean gen-sources sv2v synth report
