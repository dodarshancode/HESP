# configuration

TEST_CASE = stream
BUILD_DIR = ../../build/$(TEST_CASE)

UNAME_S := $(shell uname -s)

# Toolchain overrides:
#   make CXX=g++-14
#   make stream-omp-host CXX=clang++ OMPFLAGS='-Xpreprocessor -fopenmp' OMPLIBS='-lomp'
#   make cuda NVCC=/usr/local/cuda/bin/nvcc

CXXFLAGS ?= -O3 -march=native -std=c++17

ifeq ($(UNAME_S),Darwin)
# Apple Clang needs libomp (e.g. via Homebrew). You can override all of this.
CXX ?= clang++
OMPFLAGS ?= -Xpreprocessor -fopenmp
OMPLIBS ?= -lomp
else
CXX ?= g++
OMPFLAGS ?= -fopenmp
OMPLIBS ?=
endif

NVCC ?= nvcc
NVCCFLAGS ?= -O3 -std=c++17


# default benchmark parameters

NX    = 67108864
NWARM = 2
NIT   = 10

PARAMETERS = ${NX} ${NWARM} ${NIT}


# all

targets_cpu = $(BUILD_DIR)/$(TEST_CASE)-base $(BUILD_DIR)/$(TEST_CASE)-omp-host


.PHONY: all
all: mk-target-dir $(targets_cpu)


mk-target-dir:
	mkdir -p $(BUILD_DIR)


# build rules

$(BUILD_DIR)/$(TEST_CASE)-base: $(TEST_CASE)-base.cpp $(TEST_CASE)-util.h ../util.h | mk-target-dir
	$(CXX) $(CXXFLAGS) -o $(BUILD_DIR)/$(TEST_CASE)-base $(TEST_CASE)-base.cpp

$(BUILD_DIR)/$(TEST_CASE)-omp-host: $(TEST_CASE)-omp-host.cpp $(TEST_CASE)-util.h ../util.h | mk-target-dir
	@echo "Building OpenMP version (may need extra flags on macOS)."
	$(CXX) $(CXXFLAGS) $(OMPFLAGS) -o $(BUILD_DIR)/$(TEST_CASE)-omp-host $(TEST_CASE)-omp-host.cpp $(OMPLIBS)

$(BUILD_DIR)/$(TEST_CASE)-cuda: $(TEST_CASE)-cuda.cu $(TEST_CASE)-util.h ../util.h | mk-target-dir
	$(NVCC) $(NVCCFLAGS) -o $(BUILD_DIR)/$(TEST_CASE)-cuda $(TEST_CASE)-cuda.cu


# aliases without build directory

.PHONY: $(TEST_CASE)-base
$(TEST_CASE)-base: $(BUILD_DIR)/$(TEST_CASE)-base

.PHONY: $(TEST_CASE)-omp-host
$(TEST_CASE)-omp-host: $(BUILD_DIR)/$(TEST_CASE)-omp-host

.PHONY: $(TEST_CASE)-cuda
$(TEST_CASE)-cuda: $(BUILD_DIR)/$(TEST_CASE)-cuda


# automated benchmark target

.PHONY: bench
bench: all
	@echo "Base:"
	$(BUILD_DIR)/$(TEST_CASE)-base $(PARAMETERS)
	@echo ""
	@echo "OpenMP Host:"
	$(BUILD_DIR)/$(TEST_CASE)-omp-host $(PARAMETERS)
	@echo ""

.PHONY: bench-cuda
bench-cuda: mk-target-dir $(BUILD_DIR)/$(TEST_CASE)-cuda
	@echo "CUDA:"
	$(BUILD_DIR)/$(TEST_CASE)-cuda $(PARAMETERS)
	@echo ""


# clean target

.PHONY: clean
clean:
	rm -f $(targets_cpu) $(BUILD_DIR)/$(TEST_CASE)-cuda
