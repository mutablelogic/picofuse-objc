# Builds this with CMake: make for the host, in build/host/, or make DEVICES=<name> for a
# JSON file of devices here, such as presto for presto.json, or a board, such as
# pico_w, in build/<name>/. PICOFUSE_SDK is the installation, or else /opt/picofuse.
CMAKE ?= cmake
DEVICES ?=
BUILD_DIR ?= build/$(or $(DEVICES),host)

.PHONY: all
all:
	@$(CMAKE) -S . -B $(BUILD_DIR) $(if $(DEVICES),-D DEVICES=$(DEVICES))
	@$(CMAKE) --build $(BUILD_DIR) -j 8

.PHONY: clean
clean:
	@rm -rf build $(BUILD_DIR)
