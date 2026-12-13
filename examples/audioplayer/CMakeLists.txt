# Plays an MP3 through the sound output in the JSON file DEVICES names: host.json, or
# picolipo.json or picolipo2xl.json for a Pimoroni Pico Audio Pack. Built as
# examples/helloworld is.
cmake_minimum_required(VERSION 3.20)

# PICOFUSE_SDK path or else /opt/picofuse
set(PICOFUSE_SDK "$ENV{PICOFUSE_SDK}" CACHE PATH "The installation of picofuse and picofuse-objc")
if(NOT PICOFUSE_SDK)
    set(PICOFUSE_SDK /opt/picofuse)
endif()
include("${PICOFUSE_SDK}/cmake/picofuse_objc.cmake")

project(audioplayer C)

picofuse_objc_executable(NAME audioplayer
                         SOURCES main.m AudioPlayer.m
                         FRAMEWORKS Devices Audio)

# clip.mp3, as _clip_mp3 in clip_mp3.h
picofuse_objc_embed(audioplayer clip.mp3)
