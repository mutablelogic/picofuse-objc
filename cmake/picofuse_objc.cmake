# picofuse_objc.cmake: builds Objective-C programs against an installation of
# picofuse and picofuse-objc, for the host or a Pico board. Include it before
# project(), as it chooses the compiler, then call picofuse_objc_executable():
#
#   cmake_minimum_required(VERSION 3.20)
#   set(PICOFUSE_SDK "$ENV{PICOFUSE_SDK}" CACHE PATH "The installation of picofuse and picofuse-objc")
#   if(NOT PICOFUSE_SDK)
#       set(PICOFUSE_SDK /opt/picofuse)
#   endif()
#   include("${PICOFUSE_SDK}/cmake/picofuse_objc.cmake")
#   project(helloworld C)
#   picofuse_objc_executable(NAME helloworld SOURCES main.m)
#
# Configure with -D DEVICES=<name> for a board: the name of a JSON file beside the
# program, such as presto for presto.json, which has the board and its devices (see
# picofuse_objc_devices.cmake), or a board (pico_w, pico2_w, ...) for a program
# without one. Without it, it's for the host. On a Mac, the host compiler is the latest GCC from
# Homebrew, as clang doesn't support the GCC Objective-C runtime there.

# The prefix this file is installed in, so the one to build against
get_filename_component(_picofuse_objc_prefix "${CMAKE_CURRENT_LIST_DIR}" DIRECTORY)
set(PICOFUSE_PREFIX "${_picofuse_objc_prefix}" CACHE PATH
    "Prefix of the picofuse and picofuse-objc installation")

# The board to build for, which DEVICES says, or else the host is built for, found
# once, at the top, as a build of several programs includes this in each
include("${CMAKE_CURRENT_LIST_DIR}/picofuse_objc_devices.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/picofuse_objc_embed.cmake")
if(NOT _picofuse_objc_board_found)
    set(_picofuse_objc_board_found TRUE)
    picofuse_objc_devices_board(PICO_BOARD)
endif()

# LLVM Embedded Toolchain for Arm, which compiles for a board: the Arm GNU
# toolchain has no Objective-C compiler, but links, as picofuse is built against
# its C library
set(LLVM_ARM_TOOLCHAIN "/opt/LLVM-ET-Arm-19.1.5-Darwin-universal" CACHE PATH
    "LLVM Embedded Toolchain for Arm, used for Pico builds")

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
elseif(CMAKE_HOST_APPLE AND NOT CMAKE_C_COMPILER)
    # The latest of one Homebrew's GCCs: Apple Silicon's in /opt/homebrew, so not
    # an Intel one in /usr/local beside it, whose objects wouldn't link
    file(GLOB _picofuse_objc_gccs /opt/homebrew/bin/gcc-[0-9]*)
    if(NOT _picofuse_objc_gccs)
        file(GLOB _picofuse_objc_gccs /usr/local/bin/gcc-[0-9]*)
    endif()
    if(NOT _picofuse_objc_gccs)
        message(FATAL_ERROR "GCC not found: install it with Homebrew, or set CMAKE_C_COMPILER")
    endif()
    list(SORT _picofuse_objc_gccs COMPARE NATURAL)
    list(GET _picofuse_objc_gccs -1 CMAKE_C_COMPILER)
endif()

# picofuse_objc_executable(NAME <target>
#                          SOURCES <file> ...
#                          [FRAMEWORKS <framework> ...]
#                          [FILESYSTEMS <filesystem> ...]
#                          [LIBRARIES <lib> ...]
#                          [VERSION <version>])
#
# Builds SOURCES into <target> (<target>.elf for a board), linked against the
# Application framework, and so Foundation and the runtime, any other FRAMEWORKS,
# such as Graphics, and any other installed LIBRARIES. A framework is linked with
# what it needs, such as picofuse's drivers for Graphics, and only the parts of it
# the program uses are. NAME and VERSION are what the program reports as its name
# and version on a board. With the JSON file DEVICES names beside its sources, or
# host.json, the devices it describes are NXDeviceManager's, which
# NXApplicationFeatureDevices makes, and only their classes are linked (see
# picofuse_objc_devices.cmake), so FRAMEWORKS has Devices. With FRAMEWORKS Filesystem,
# NXFileManager is linked, which NXApplicationFeatureFiles makes, and on a board, only
# the FILESYSTEMS named, fat and littlefs: LittleFS if there are none, for flash, and
# FAT as well on a board with a card slot, the Presto. It's a macro, as the first call sets the compiler and linker up in the
# calling directory.
macro(picofuse_objc_executable)
    if(NOT _PICOFUSE_OBJC_READY)
        set(_PICOFUSE_OBJC_READY TRUE)

        # Objective-C is compiled by the same compiler as C, and GCC compiles it
        # as C89 otherwise
        set(CMAKE_OBJC_COMPILER "${CMAKE_C_COMPILER}")
        enable_language(OBJC)
        if(CMAKE_HOST_APPLE AND NOT CMAKE_CROSSCOMPILING AND CMAKE_OBJC_COMPILER_ID MATCHES "Clang")
            message(FATAL_ERROR "clang doesn't support the GCC Objective-C runtime on macOS: "
                "use GCC, e.g. -D CMAKE_C_COMPILER=gcc-16")
        endif()
        add_compile_options($<$<COMPILE_LANGUAGE:OBJC>:-std=gnu11>)

        # On a board, each function and variable in a section of its own, so what
        # isn't used is dropped, and built for size without a build type
        if(CMAKE_CROSSCOMPILING)
            add_compile_options(-ffunction-sections -fdata-sections)
            if(NOT CMAKE_BUILD_TYPE)
                add_compile_options(-Os)
            endif()
        endif()

        # Link a board's programs with the Arm GNU toolchain. noexecstack, as the
        # linker warns otherwise about objects in its C library.
        if(CMAKE_CROSSCOMPILING)
            find_program(ARM_GNU_GCC arm-none-eabi-gcc REQUIRED)
            foreach(_picofuse_objc_lang C OBJC)
                set(CMAKE_${_picofuse_objc_lang}_LINK_EXECUTABLE
                    "\"${ARM_GNU_GCC}\" -Wl,-z,noexecstack <LINK_FLAGS> <OBJECTS> -o <TARGET> <LINK_LIBRARIES>")
            endforeach()
        endif()

        # picofuse's own, which finds the libraries for the board or host
        set(_picofuse_objc_executable "${PICOFUSE_PREFIX}/cmake/picofuse_executable.cmake")
        if(NOT EXISTS "${_picofuse_objc_executable}")
            message(FATAL_ERROR "picofuse isn't installed in ${PICOFUSE_PREFIX}: set PICOFUSE_PREFIX")
        endif()
        include("${_picofuse_objc_executable}")
    endif()
    _picofuse_objc_executable(${ARGN})
endmacro()

function(_picofuse_objc_executable)
    cmake_parse_arguments(_ARG "" "NAME;VERSION" "FILESYSTEMS;FRAMEWORKS;LIBRARIES;SOURCES" ${ARGN})
    if(NOT _ARG_NAME OR NOT _ARG_SOURCES)
        message(FATAL_ERROR "picofuse_objc_executable: NAME and SOURCES are required")
    endif()

    # Each framework's library, such as picofuse-objc-graphics for Graphics
    set(_frameworks)
    foreach(_framework IN LISTS _ARG_FRAMEWORKS)
        string(TOLOWER "${_framework}" _framework)
        if(NOT EXISTS "${PICOFUSE_PREFIX}/lib/${PICOFUSE_TARGET}/pkgconfig/picofuse-objc-${_framework}.pc")
            message(FATAL_ERROR "picofuse_objc_executable: no ${_framework} framework in "
                "${PICOFUSE_PREFIX} for ${PICOFUSE_TARGET}")
        endif()
        list(APPEND _frameworks picofuse-objc-${_framework})
    endforeach()
    set(_version)
    if(_ARG_VERSION)
        set(_version VERSION ${_ARG_VERSION})
    endif()
    picofuse_executable(
        NAME ${_ARG_NAME}
        ${_version}
        LIBRARIES ${_frameworks} picofuse-objc-application ${_ARG_LIBRARIES}
        SOURCES ${_ARG_SOURCES}
    )

    # C's maths, such as sqrtf(), which is a library of its own on Linux
    if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
        target_link_libraries(${_ARG_NAME} PRIVATE m)
    endif()

    # Its devices, if it has the file DEVICES names
    picofuse_objc_devices_file("${CMAKE_CURRENT_SOURCE_DIR}" _devices)
    if(_devices)
        if(NOT "Devices" IN_LIST _ARG_FRAMEWORKS AND NOT "devices" IN_LIST _ARG_FRAMEWORKS)
            message(FATAL_ERROR "picofuse_objc_executable: ${_devices} needs FRAMEWORKS Devices")
        endif()
        picofuse_objc_devices(${_ARG_NAME} "${_devices}")
    endif()

    picofuse_objc_link_managers(${_ARG_NAME} ${_ARG_FRAMEWORKS} FILESYSTEMS ${_ARG_FILESYSTEMS})
endfunction()
