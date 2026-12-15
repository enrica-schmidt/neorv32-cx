# ================================================================================ #
# Convert NEORV32 setup using a pre-configured wrapper into an all-Verilog design  #
# -------------------------------------------------------------------------------- #
# The NEORV32 RISC-V Processor - https://github.com/stnolting/neorv32              #
# Copyright (c) NEORV32 contributors.                                              #
# Copyright (c) 2020 - 2026 Stephan Nolting. All rights reserved.                  #
# Licensed under the BSD-3-Clause license, see LICENSE for details.                #
# SPDX-License-Identifier: BSD-3-Clause                                            #
# ================================================================================ #

.DEFAULT_GOAL := help
all: clean convert sim

# Executables
GHDL ?= ghdl
SIMULATOR ?= verilator

# Build directory
BUILD ?= build

# NEORV32 VHDL sources
NEORV32_HOME  ?= ../..
NEORV32_FFILE := $(shell cat $(NEORV32_HOME)/rtl/file_list_core.f)
NEORV32_SRCS  := $(subst $$NEORV32_HOME,$(NEORV32_HOME),$(NEORV32_FFILE))

# VHDL conversion wrapper entity/file name
WRAPPER ?= neorv32_verilog_wrapper

# Exclude default core files (to replace them by custom Verilog modules)
VHDL_EXCLUDE ?= neorv32_cpu_alu_cfu.vhd neorv32_imem.vhd
VHDL_SRC = $(filter-out $(addprefix %,$(VHDL_EXCLUDE)),$(NEORV32_SRCS))

# Verilog sources
VERILOG_SRC ?= $(wildcard cfu_cx_efpga/*.v) $(filter-out cfu_cx_efpga/fabric_files/gf180mcuD_latchmap.v,$(wildcard cfu_cx_efpga/fabric_files/*.v))
VERILOG_TB ?= neorv32_verilog_tb.v
VERILOG_SRCS = $(VERILOG_TB) $(WRAPPER).v $(VERILOG_SRC)

# Simulation
VERILATOR_ARGS = -Wno-fatal --binary --Mdir $(BUILD) -Icfu_cx_efpga --top-module neorv32_verilog_tb
ICARUS_ARGS = -g2012

# Emulation
# Emulation (hardwired bitstream via .vh)
EMULATE ?= 0
BITSTREAM_VH ?= bitstream/bitstream.vh 
EMULATE_CONFIG_FALLBACK_VH ?= bitstream/x11_config_fallback.vh

ifeq ($(EMULATE), 1)
VERILATOR_ARGS += -DEMULATION -I$(dir $(BITSTREAM_VH)) $(BITSTREAM_VH) $(EMULATE_CONFIG_FALLBACK_VH)
ICARUS_ARGS    += -D EMULATION -I$(dir $(BITSTREAM_VH)) $(BITSTREAM_VH) $(EMULATE_CONFIG_FALLBACK_VH)
endif

# Dump waveform data
DUMP_WAVE ?= 0
ifeq ($(DUMP_WAVE), 1)
VERILATOR_ARGS += -DDUMP_WAVE=1 --trace --trace-fst
ICARUS_ARGS += -DDUMP_WAVE=1
endif

# -----------------------------------------------------------------------------
# Convert to Verilog and show instantiation prototype
# -----------------------------------------------------------------------------

$(WRAPPER).v:
	@echo "Converting to Verilog: $(WRAPPER).vhd -> $(WRAPPER).v"
	@mkdir -p $(BUILD)
	@echo "NEORV32 VHDL source files:"
	@echo $(VHDL_SRC)
	@echo "Excluded NEORV32 VHDL core files:"
	@echo $(VHDL_EXCLUDE)
	@echo "Running conversion..."
	@$(GHDL) -i --std=08 --work=neorv32 --workdir=$(BUILD) -Pbuild $(VHDL_SRC) $(WRAPPER).vhd
	@$(GHDL) -m --std=08 --work=neorv32 --workdir=$(BUILD) $(WRAPPER)
	@$(GHDL) synth --std=08 --work=neorv32 --workdir=$(BUILD) -Pbuild --out=verilog $(WRAPPER) > $(WRAPPER).v

prototype: $(WRAPPER).v
	@echo "-----------------------------------------------"
	@echo "Verilog instantiation prototype"
	@echo "-----------------------------------------------"
	@sed -n "/module $(WRAPPER)/,/);/p" $(WRAPPER).v
	@echo "-----------------------------------------------"

convert: $(WRAPPER).v prototype

# -----------------------------------------------------------------------------
# Run Verilog simulation
# -----------------------------------------------------------------------------

sim: $(WRAPPER).v
	@echo "Verilog source files:"
	@echo $(VERILOG_SRCS)
ifeq ($(SIMULATOR), iverilog)
	@echo "Running simulation with Icarus Verilog"
	@mkdir -p $(BUILD)
	@iverilog $(ICARUS_ARGS) -o $(BUILD)/neorv32-iverilog $(VERILOG_SRCS)
	@vvp $(BUILD)/neorv32-iverilog
else ifeq ($(SIMULATOR), verilator)
	@echo "Running simulation with Verilator"
	@mkdir -p $(BUILD)
	@verilator $(VERILATOR_ARGS) $(VERILOG_SRCS)
	@./$(BUILD)/Vneorv32_verilog_tb
else
	$(error Unsupported SIMULATOR: $(SIMULATOR))
endif
ifeq ($(DUMP_WAVE), 1)
	@echo "Dumping waveform data to 'wave.fst'"
endif

.PHONY: fabric_build_demo_fabric fabric_generate_bitstream fabric_run_simulation sw_get_main setup sim_neorv_with_fabric emulate_neorv_with_fabric

fabric_build_demo_fabric:
	$(MAKE) -C ../fabulous_efpga_neorv_cx/Test/ build_demo_fabric
	rm -rf ./cfu_cx_efpga/fabric_files/ && mkdir -p ./cfu_cx_efpga/fabric_files/ && cp -r ../fabulous_efpga_neorv_cx/Test/build/fabric_files/ ./cfu_cx_efpga/

fabric_generate_bitstream: 
	$(MAKE) -C ../fabulous_efpga_neorv_cx/Test/ build_test_design
	rm -f ./cfu_cx_efpga/bitstream/bitstream.hex ./cfu_cx_efpga/bitstream/bitstream.vh
	mkdir -p bitstream/ && cp ../fabulous_efpga_neorv_cx/Test/build/sequential_16bit_en.hex ./bitstream/bitstream.hex
	mkdir -p bitstream/ && cp ../fabulous_efpga_neorv_cx/Test/build/sequential_16bit_en.vh ./bitstream/bitstream.vh

fabric_run_simulation:
	$(MAKE) -C ../fabulous_efpga_neorv_cx/Test/ run_simulation

sw_get_main:
	$(MAKE) -C sw/demo_cfu_cx_efpga/ USER_FLAGS=-DUART0_SIM_MODE clean hex
	cp sw/demo_cfu_cx_efpga/neorv32_raw_exe.hex ./cfu_cx_efpga/neorv32_raw_exe.hex
	$(MAKE) -C sw/demo_cfu_cx_efpga/ clean

setup: fabric_build_demo_fabric fabric_generate_bitstream sw_get_main

sim_neorv_with_fabric: 
	$(MAKE) setup
	$(MAKE) clean convert sim

emulate_neorv_with_fabric: 
	$(MAKE) setup
	$(MAKE) clean convert
	$(MAKE) sim EMULATE=1


# -----------------------------------------------------------------------------
# Help
# -----------------------------------------------------------------------------

help:
	@echo "NEORV32 Verilog Conversion and Test"
	@echo ""
	@echo "Targets:"
	@echo "  help       Show this text"
	@echo "  convert    Convert NEORV32 to Verilog (generate $(WRAPPER).v)"
	@echo "  prototype  Show Verilog instantiation prototype"
	@echo "  sim        Run simulation with Icarus-Verilog or Verilator"
	@echo "  clean      Remove all build artifacts"
	@echo "  all        clean + convert + sim"
	@echo ""
	@echo "Variables:"
	@echo "  GHDL          GHDL executable; default = $(GHDL)"
	@echo "  WRAPPER       VHDL conversion wrapper; default = $(WRAPPER)"
	@echo "  VHDL_EXCLUDE  Default NEORV32 VHDL core files to exclude from conversion"
	@echo "  VERILOG_SRC   Custom Verilog (substitution) modules"
	@echo "  SIMULATOR     Verilog simulator; 'iverilog' or 'verilator'; default = $(SIMULATOR)"
	@echo "  DUMP_WAVE     Dump waveform data to 'wave.fst' when 1; default = $(DUMP_WAVE)"
	@echo ""
	@echo "Simple example:"
	@echo "  make SIMULATOR=verilator DUMP_WAVE=1 clean convert sim"
	@echo ""
	@echo "Default NEORV32 VHDL files can be excluded from the VHDL-to-Verilog conversion,"
	@echo "leaving them as black box instances in the resulting all-Verilog netlist. These"
	@echo "black box instances can be bind to custom Verilog moduless. Note that the substituted"
	@echo "Verilog modules must provide identical interfaces (parameters and ports)."
	@echo ""
	@echo "Example: Replace the default NEORV32 DMEM RAM component by a custom Verilog module."
	@echo "  make VHDL_EXCLUDE=neorv32_dmem.vhd VERILOG_SRC=modules/neorv32_dmem.v clean convert sim"
	@echo "--------use sim_neorv_with_fabric to build the fabric, generate bitstream, compile main.c, copy files, convert vhdl to verilog and simulate everything"

# -----------------------------------------------------------------------------
# Clean up
# -----------------------------------------------------------------------------

clean:
	@echo "Removing artifacts..."
	@rm -rf $(BUILD)
	@rm -f $(WRAPPER).v *.vcd *.fst *.log
