# Blinks the board's LED, on and off every --interval, until it's
# interrupted. Built as examples/helloworld is.
cmake_minimum_required(VERSION 3.20)

# The installation of picofuse and picofuse-objc: PICOFUSE_SDK, in CMake or the
# environment, or else /opt/picofuse
set(PICOFUSE_SDK "$ENV{PICOFUSE_SDK}" CACHE PATH "The installation of picofuse and picofuse-objc")
if(NOT PICOFUSE_SDK)
    set(PICOFUSE_SDK /opt/picofuse)
endif()
include("${PICOFUSE_SDK}/cmake/picofuse_objc.cmake")

project(blink C)

picofuse_objc_executable(NAME blink SOURCES main.m Blinker.m)
