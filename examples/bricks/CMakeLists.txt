# Breaks bricks on a display until it's interrupted, the one PICO_DISPLAY names,
# which is all that's linked. Built as examples/helloworld is.
cmake_minimum_required(VERSION 3.20)

# The installation they're in, wherever it was unpacked, which has picofuse's helper,
# or else /opt/picofuse, as from the source
get_filename_component(_picofuse_prefix "${CMAKE_CURRENT_LIST_DIR}/../.." ABSOLUTE)
if(NOT EXISTS "${_picofuse_prefix}/cmake/picofuse_executable.cmake")
    set(_picofuse_prefix "/opt/picofuse")
endif()
set(PICOFUSE_PREFIX "${_picofuse_prefix}" CACHE PATH "Prefix of the picofuse installation")
include("${PICOFUSE_PREFIX}/cmake/picofuse_objc.cmake")

project(bricks C)

# The display it's built for - see definitions.cmake
include(${CMAKE_CURRENT_LIST_DIR}/definitions.cmake)

picofuse_objc_executable(NAME bricks
                         SOURCES main.m Game.m Ball.m Wall.m Hardware.m
                         FRAMEWORKS Devices)
target_compile_definitions(bricks PRIVATE ${EXAMPLE_DEFINITIONS})
