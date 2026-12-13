# Builds all the examples, against an installation of picofuse and picofuse-objc, for the
# host:
#
#   cmake -S examples -B build/host && cmake --build build/host
#
# or for a board, with -D DEVICES=pico_w. Each example can be built on its own too.
# They're built against the installation PICOFUSE_SDK names, or else /opt/picofuse.
cmake_minimum_required(VERSION 3.20)

# The installation of picofuse and picofuse-objc: PICOFUSE_SDK, in CMake or the
# environment, or else /opt/picofuse
set(PICOFUSE_SDK "$ENV{PICOFUSE_SDK}" CACHE PATH "The installation of picofuse and picofuse-objc")
if(NOT PICOFUSE_SDK)
    set(PICOFUSE_SDK /opt/picofuse)
endif()
include("${PICOFUSE_SDK}/cmake/picofuse_objc.cmake")

project(examples C)

add_subdirectory(audioplayer)
add_subdirectory(audiostreamer)
add_subdirectory(audiotones)
add_subdirectory(blink)
add_subdirectory(bricks)
add_subdirectory(helloworld)
add_subdirectory(sensors)
add_subdirectory(slideshow)
add_subdirectory(temperature)
add_subdirectory(userbutton)
