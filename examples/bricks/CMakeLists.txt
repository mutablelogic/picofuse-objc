# Breaks bricks on a display until it's interrupted, the one the JSON file DEVICES names
# describes, such as presto for presto.json, or host.json, which is all that's linked. Built as examples/helloworld
# is.
cmake_minimum_required(VERSION 3.20)

# The installation of picofuse and picofuse-objc: PICOFUSE_SDK, in CMake or the
# environment, or else /opt/picofuse
set(PICOFUSE_SDK "$ENV{PICOFUSE_SDK}" CACHE PATH "The installation of picofuse and picofuse-objc")
if(NOT PICOFUSE_SDK)
    set(PICOFUSE_SDK /opt/picofuse)
endif()
include("${PICOFUSE_SDK}/cmake/picofuse_objc.cmake")

project(bricks C)

picofuse_objc_executable(NAME bricks
                         SOURCES main.m Game.m Ball.m Wall.m Hardware.m
                         FRAMEWORKS Devices)
