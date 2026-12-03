# Builds all the examples, against an installation of picofuse and picofuse-objc, for the
# host:
#
#   cmake -S examples -B build-examples && cmake --build build-examples
#
# or for a board, with -D PICO_BOARD=pico_w. Each example can be built on its own too.
# They're built against the installation they're in, or else /opt/picofuse: set
# -D PICOFUSE_PREFIX for another.
cmake_minimum_required(VERSION 3.20)

# The installation they're in, wherever it was unpacked, which has picofuse's helper,
# or else /opt/picofuse, as from the source
get_filename_component(_picofuse_prefix "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
if(NOT EXISTS "${_picofuse_prefix}/cmake/picofuse_executable.cmake")
    set(_picofuse_prefix "/opt/picofuse")
endif()
set(PICOFUSE_PREFIX "${_picofuse_prefix}" CACHE PATH "Prefix of the picofuse installation")
include("${PICOFUSE_PREFIX}/cmake/picofuse_objc.cmake")

project(examples C)

add_subdirectory(blink)
add_subdirectory(bricks)
add_subdirectory(helloworld)
add_subdirectory(temperature)
add_subdirectory(userbutton)
