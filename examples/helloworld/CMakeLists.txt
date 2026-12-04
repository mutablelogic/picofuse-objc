# Prints "Hello world", then quits. Built against an installation of picofuse
# and picofuse-objc, for the host:
#
#   cmake -B build && cmake --build build && build/helloworld
#
# or for a board, with -D DEVICES=pico_w, when it's build/helloworld.elf.
# It's built against the installation PICOFUSE_SDK names, or else /opt/picofuse.
cmake_minimum_required(VERSION 3.20)

# The installation of picofuse and picofuse-objc: PICOFUSE_SDK, in CMake or the
# environment, or else /opt/picofuse
set(PICOFUSE_SDK "$ENV{PICOFUSE_SDK}" CACHE PATH "The installation of picofuse and picofuse-objc")
if(NOT PICOFUSE_SDK)
    set(PICOFUSE_SDK /opt/picofuse)
endif()
include("${PICOFUSE_SDK}/cmake/picofuse_objc.cmake")

project(helloworld C)

picofuse_objc_executable(
    NAME helloworld
    SOURCES main.m HelloWorld.m
)
