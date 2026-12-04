# Prints "Hello world", then quits. Built against an installation of picofuse
# and picofuse-objc, for the host:
#
#   cmake -B build && cmake --build build && build/helloworld
#
# or for a board, with -D DEVICES=pico_w, when it's build/helloworld.elf.
# They're built against the installation they're in, or else /opt/picofuse: set
# -D PICOFUSE_PREFIX for another.
cmake_minimum_required(VERSION 3.20)

# The installation they're in, wherever it was unpacked, which has picofuse's helper,
# or else /opt/picofuse, as from the source
get_filename_component(_picofuse_prefix "${CMAKE_CURRENT_LIST_DIR}/../.." ABSOLUTE)
if(NOT EXISTS "${_picofuse_prefix}/cmake/picofuse_executable.cmake")
    set(_picofuse_prefix "/opt/picofuse")
endif()
set(PICOFUSE_PREFIX "${_picofuse_prefix}" CACHE PATH "Prefix of the picofuse installation")
include("${PICOFUSE_PREFIX}/cmake/picofuse_objc.cmake")

project(helloworld C)

picofuse_objc_executable(
    NAME helloworld
    SOURCES main.m HelloWorld.m
)
