# Plays an internet radio station's MP3 stream through the sound output in the JSON
# file DEVICES names: host.json, or picolipo2xl.json for a Pimoroni Pico Audio Pack.
# Built as examples/helloworld is. On a Pico W, WIFI_SSID and WIFI_PASSWORD from the build's environment are the
# network it joins, and STREAMER_URL, if it's set, the station.
cmake_minimum_required(VERSION 3.20)

# PICOFUSE_SDK path or else /opt/picofuse
set(PICOFUSE_SDK "$ENV{PICOFUSE_SDK}" CACHE PATH "The installation of picofuse and picofuse-objc")
if(NOT PICOFUSE_SDK)
    set(PICOFUSE_SDK /opt/picofuse)
endif()
include("${PICOFUSE_SDK}/cmake/picofuse_objc.cmake")

project(audiostreamer C)

picofuse_objc_executable(NAME audiostreamer
                         SOURCES main.m AudioStreamer.m
                         FRAMEWORKS Devices Audio Network)

# The network and station from the environment, when they're set
foreach(_var WIFI_SSID WIFI_PASSWORD STREAMER_URL)
    if(NOT "$ENV{${_var}}" STREQUAL "")
        target_compile_definitions(audiostreamer PRIVATE ${_var}="$ENV{${_var}}")
    endif()
endforeach()
