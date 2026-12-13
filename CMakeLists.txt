cmake_minimum_required(VERSION 3.20)

# Where picofuse is installed (its `make install PREFIX=...`)
set(PICOFUSE_PREFIX "/opt/picofuse" CACHE PATH "Prefix of the picofuse installation")

# The board to build for (e.g. pico2_w), or else the host is built for
set(PICO_BOARD "" CACHE STRING "Pico board")

# LLVM Embedded Toolchain for Arm, which compiles for a Pico: the Arm GNU
# toolchain has no Objective-C compiler.
set(LLVM_ARM_TOOLCHAIN "/opt/LLVM-ET-Arm-19.1.5-Darwin-universal" CACHE PATH
    "LLVM Embedded Toolchain for Arm, used for Pico builds")

# Cross-compile for a board. This has to happen before project(), which checks
# that the compiler works.
if(PICO_BOARD)
    set(CMAKE_SYSTEM_NAME Generic)
    set(CMAKE_SYSTEM_PROCESSOR arm)
    set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
    if(NOT CMAKE_C_COMPILER)
        set(CMAKE_C_COMPILER "${LLVM_ARM_TOOLCHAIN}/bin/clang")
        if(NOT EXISTS "${CMAKE_C_COMPILER}")
            message(FATAL_ERROR "${CMAKE_C_COMPILER} not found: set LLVM_ARM_TOOLCHAIN")
        endif()
    endif()
    set(CMAKE_C_COMPILER_TARGET arm-none-eabi)
    set(CMAKE_OBJC_COMPILER_TARGET arm-none-eabi)
endif()

project(picofuse-objc C)

# Objective-C is compiled by the same compiler as C
set(CMAKE_OBJC_COMPILER "${CMAKE_C_COMPILER}" CACHE FILEPATH "Objective-C compiler")
enable_language(OBJC)

if(APPLE AND CMAKE_OBJC_COMPILER_ID MATCHES "Clang")
    message(FATAL_ERROR "clang doesn't support the GCC Objective-C runtime on macOS: "
        "use GCC, e.g. -D CMAKE_C_COMPILER=gcc-16")
endif()

if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

# picofuse. This also makes the libraries for the board or host known to
# pkg-config.
set(_picofuse "${PICOFUSE_PREFIX}/cmake/picofuse_executable.cmake")
if(NOT EXISTS "${_picofuse}")
    message(FATAL_ERROR "picofuse isn't installed in ${PICOFUSE_PREFIX}: set PICOFUSE_PREFIX")
endif()
include("${_picofuse}")
if(NOT PICOFUSE_TARGET)
    message(FATAL_ERROR "picofuse in ${PICOFUSE_PREFIX} is an older installation, "
        "without lib/<target>: run make install in picofuse again")
endif()
find_package(PkgConfig REQUIRED)
pkg_check_modules(PICOFUSE_SYS REQUIRED IMPORTED_TARGET picofuse-sys)
pkg_check_modules(PICOFUSE_HID REQUIRED IMPORTED_TARGET picofuse-hid)
pkg_check_modules(PICOFUSE_PIX REQUIRED IMPORTED_TARGET picofuse-pix)
pkg_check_modules(PICOFUSE_DEV REQUIRED IMPORTED_TARGET picofuse-dev)
pkg_check_modules(PICOFUSE_NET REQUIRED IMPORTED_TARGET picofuse-net)
pkg_check_modules(PICOFUSE_FS REQUIRED IMPORTED_TARGET picofuse-fs)
pkg_check_modules(PICOFUSE_SND REQUIRED IMPORTED_TARGET picofuse-snd)

# Link Pico programs with the Arm GNU toolchain, as picofuse is compiled against
# its C library and its linker flags are for GNU ld. LLVM only compiles.
#
# noexecstack, as otherwise the linker warns about objects in the C library which
# don't say whether they need an executable stack, unlike those from LLVM. It
# only changes a marker in the .elf, which nothing on a Pico reads.
if(CMAKE_CROSSCOMPILING)
    find_program(ARM_GNU_GCC arm-none-eabi-gcc REQUIRED)
    foreach(_lang C OBJC)
        set(CMAKE_${_lang}_LINK_EXECUTABLE
            "\"${ARM_GNU_GCC}\" -Wl,-z,noexecstack <LINK_FLAGS> <OBJECTS> -o <TARGET> <LINK_LIBRARIES>")
    endforeach()
endif()

# Compile options. GCC compiles Objective-C as C89 otherwise, and not C as it
# does .c files. (CMake doesn't know that, so CMAKE_OBJC_STANDARD has no effect.)
add_compile_options(-Wall -Wextra $<$<COMPILE_LANGUAGE:OBJC>:-std=gnu11>)

# On a board, smaller code: a release is built for size rather than speed, and each
# function and variable is in a section of its own, so a program's --gc-sections
# drops those it doesn't use, rather than keeping a whole object file for one
if(CMAKE_CROSSCOMPILING)
    foreach(_lang C OBJC)
        set(CMAKE_${_lang}_FLAGS_RELEASE "-Os -DNDEBUG")
    endforeach()
    add_compile_options(-ffunction-sections -fdata-sections)
endif()

# The devices a program's built for, described in JSON, for the examples, which are
# built for PICO_BOARD
include(${CMAKE_CURRENT_LIST_DIR}/cmake/picofuse_objc_devices.cmake)
include(${CMAKE_CURRENT_LIST_DIR}/cmake/picofuse_objc_embed.cmake)

# Install rules
include(${CMAKE_CURRENT_LIST_DIR}/cmake/install.cmake)

# What a program outside this tree builds with: see examples/helloworld
install(FILES ${CMAKE_CURRENT_LIST_DIR}/cmake/picofuse_objc.cmake
              ${CMAKE_CURRENT_LIST_DIR}/cmake/picofuse_objc_devices.cmake
              ${CMAKE_CURRENT_LIST_DIR}/cmake/picofuse_objc_embed.cmake DESTINATION cmake)

# The examples' sources, built from the installation with examples/CMakeLists.txt
install(DIRECTORY ${CMAKE_CURRENT_LIST_DIR}/examples/ DESTINATION examples
    PATTERN "build*" EXCLUDE)

# The tutorial, beside the examples it links to, without GitBook's own files
install(FILES ${CMAKE_CURRENT_LIST_DIR}/tutorial/README.md
              ${CMAKE_CURRENT_LIST_DIR}/tutorial/INSTALLATION.md
              ${CMAKE_CURRENT_LIST_DIR}/tutorial/SUMMARY.md
              ${CMAKE_CURRENT_LIST_DIR}/tutorial/pix_ui.md DESTINATION tutorial)

# Objective-C runtime
add_subdirectory(src/runtime/gcc)

# Foundation
add_subdirectory(src/Foundation)

# Application
add_subdirectory(src/Application)

# Graphics
add_subdirectory(src/Graphics)

# Audio
add_subdirectory(src/Audio)

# Devices
add_subdirectory(src/Devices)

# Network
add_subdirectory(src/Network)

# Filesystem
add_subdirectory(src/Filesystem)

# Tests
include(CTest)
add_subdirectory(test)
