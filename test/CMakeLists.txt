# On a board, a test is flashed and run with picofuse's testrunner, from the
# installation's host build: through a debug probe, or with PICOFUSE_TEST_PICOTOOL,
# over USB, with picotool, its output over USB too (see test/test.h)
set(PICOFUSE_TEST_PICOTOOL "" CACHE FILEPATH
    "picotool, to run a board's tests over USB rather than through a debug probe")
if(CMAKE_CROSSCOMPILING)
    set(TESTRUNNER "${PICOFUSE_PREFIX}/bin/testrunner" CACHE FILEPATH
        "picofuse's testrunner, which runs a board's tests")
    if(PICOFUSE_TEST_PICOTOOL)
        set(_runner --picotool "${PICOFUSE_TEST_PICOTOOL}")
        add_compile_definitions(TEST_STDIO_USB)
    else()
        pkg_get_variable(_platform picosdk platform)
        string(REGEX REPLACE "-.*$" "" _chip "${_platform}") # rp2350-arm-s => rp2350
        set(_runner --target target/${_chip}.cfg)
    endif()
endif()

# objc_executable(NAME SOURCES... [LIBRARIES <lib> ...])
#
# Builds a program against the Objective-C runtime and any other LIBRARIES.
function(objc_executable NAME)
    cmake_parse_arguments(_ARG "" "" "LIBRARIES" ${ARGN})
    picofuse_executable(
        NAME ${NAME}
        LIBRARIES picofuse-sys
        SOURCES ${_ARG_UNPARSED_ARGUMENTS}
    )
    target_link_libraries(${NAME} PRIVATE ${_ARG_LIBRARIES} picofuse-objc-gcc)

    # Constant strings are part of Foundation, so the tests have their own otherwise
    if(NOT "picofuse-objc-foundation" IN_LIST _ARG_LIBRARIES)
        target_compile_options(${NAME} PRIVATE
            $<$<COMPILE_LANGUAGE:OBJC>:-fconstant-string-class=TestString>)
    endif()
endfunction()

# objc_test_add(NAME [TIMEOUT <seconds>] COMMAND...)
#
# Registers a program with CTest, which runs COMMAND on a host, and on a board, the
# runner, which waits TIMEOUT seconds for it, or its own default.
function(objc_test_add NAME)
    cmake_parse_arguments(_ADD "" "TIMEOUT" "" ${ARGN})
    if(CMAKE_CROSSCOMPILING)
        set(_timeout)
        if(_ADD_TIMEOUT)
            set(_timeout --timeout ${_ADD_TIMEOUT})
        endif()
        add_test(NAME ${NAME}
            COMMAND ${TESTRUNNER} ${_timeout} ${_runner}
                    $<TARGET_FILE:${NAME}>)

        # There's only one board
        set_tests_properties(${NAME} PROPERTIES RESOURCE_LOCK board)
    else()
        add_test(NAME ${NAME} COMMAND ${_ADD_UNPARSED_ARGUMENTS})
    endif()
endfunction()

# objc_test(NAME SOURCES... [LIBRARIES <lib> ...] [TESTRUNNER_TIMEOUT <seconds>])
#
# Builds a test, and registers it with CTest, with TESTRUNNER_TIMEOUT for a board's
# runner, for one which takes longer than its default.
function(objc_test NAME)
    cmake_parse_arguments(_ARG "" "TESTRUNNER_TIMEOUT" "" ${ARGN})
    objc_executable(${NAME} ${_ARG_UNPARSED_ARGUMENTS})
    if(_ARG_TESTRUNNER_TIMEOUT)
        objc_test_add(${NAME} TIMEOUT ${_ARG_TESTRUNNER_TIMEOUT} ${NAME})
    else()
        objc_test_add(${NAME} ${NAME})
    endif()
endfunction()

# objc_panic_test(NAME MESSAGE SOURCES... [DEFINITIONS <name>=<value> ...]
#                 [LIBRARIES <lib> ...])
#
# As objc_test(), but the test has to panic, with a message that matches a regular
# expression. A program can only panic once, so there's one for each case, for which
# DEFINITIONS can be used to choose between those in the same source.
function(objc_panic_test NAME MESSAGE)
    cmake_parse_arguments(_ARG "" "" "DEFINITIONS;LIBRARIES" ${ARGN})
    objc_executable(${NAME} ${_ARG_UNPARSED_ARGUMENTS} LIBRARIES ${_ARG_LIBRARIES})
    target_compile_definitions(${NAME} PRIVATE ${_ARG_DEFINITIONS})

    # A host program which aborts always fails, whatever it printed, other than in a
    # shell
    objc_test_add(${NAME} sh -c "\"$<TARGET_FILE:${NAME}>\" || true")
    set_tests_properties(${NAME} PROPERTIES
        PASS_REGULAR_EXPRESSION "\\[PANIC\\] ${MESSAGE}")
endfunction()

# Print "hello, world" from a constant string.
objc_test(objc_001
    objc_001/main.m
    TestString.m
)

# +initialize is called once, superclass first, with the class as the receiver.
objc_test(objc_002
    objc_002/main.m
)

# Constant strings: length, contents and equality.
objc_test(objc_003
    objc_003/main.m
    TestString.m
)

# Instances: class, name, identity, and messages to nil.
objc_test(objc_004
    objc_004/main.m
    TestObject.m
)

# Instance variables, overriding methods, and calling super.
objc_test(objc_005
    objc_005/main.m
    TestObject.m
)

# Categories: adding methods to a class, including a root class.
objc_test(objc_006
    objc_006/main.m
    TestObject.m
    TestString.m
)

# A category replaces a method of its class, but not of the superclass.
objc_test(objc_007
    objc_007/main.m
    TestObject.m
)

# Class messages: to a returned class, and where method types conflict.
objc_test(objc_008
    objc_008/main.m
)

# Root classes, and looking up classes and superclasses by name.
objc_test(objc_009
    objc_009/main.m
)

# Whether classes and instances respond to selectors.
objc_test(objc_010
    objc_010/main.m
    TestObject.m
)

# Selector names, and the hidden _cmd argument.
objc_test(objc_011
    objc_011/main.m
)

# Type encodings.
objc_test(objc_012
    objc_012/main.m
)

# Instance variables which are bitfields, structs or of a forward class.
objc_test(objc_013
    objc_013/main.m
    TestObject.m
)

# A subclass without +initialize has its superclass's called for it.
objc_test(objc_014
    objc_014/main.m
)

# Adopting protocols, and objects of type id<protocol>.
objc_test(objc_015
    objc_015/main.m
    TestObject.m
)

# A class adopts a protocol in a category.
objc_test(objc_016
    objc_016/main.m
    TestObject.m
)

# Protocol objects: name, equality, and those which no class adopts.
objc_test(objc_017
    objc_017/main.m
)

# A protocol which incorporates another.
objc_test(objc_018
    objc_018/main.m
    TestObject.m
)

# Variable arguments, and statics within an implementation.
objc_test(objc_019
    objc_019/main.m
)

# The same protocol in more than one module.
objc_test(objc_020
    objc_020/main.m
    objc_020/other.m
)

# @synchronized within one thread: nesting, nil, and leaving the block early.
objc_test(objc_021
    objc_021/main.m
    TestObject.m
)

# @synchronized between two threads.
objc_test(objc_022
    objc_022/main.m
    TestObject.m
)

# Many classes, categories and methods.
objc_test(objc_023
    objc_023/main.m
)

# A category has a method of the same name as its class, but of different types.
objc_test(objc_024
    objc_024/main.m
    objc_024/wide.m
)

# Two threads send the first messages to classes at the same time.
objc_test(objc_025
    objc_025/main.m
)

# objc_getClassList: every class once, resolved.
objc_test(objc_026
    objc_026/main.m
)

###############################################################################
# Foundation

# Objects, with and without a default zone.
objc_test(foundation_001
    foundation_001/main.m
    LIBRARIES picofuse-objc-foundation
)

# Zones.
objc_test(foundation_002
    foundation_002/main.m
    LIBRARIES picofuse-objc-foundation
)

# Two threads using objects and a zone.
objc_test(foundation_003
    foundation_003/main.m
    LIBRARIES picofuse-objc-foundation
)

# Autorelease pools.
objc_test(foundation_004
    foundation_004/main.m
    LIBRARIES picofuse-objc-foundation
)

# Two threads, each with their own autorelease pools.
objc_test(foundation_005
    foundation_005/main.m
    LIBRARIES picofuse-objc-foundation
)

# Durations.
objc_test(foundation_006
    foundation_006/main.m
    LIBRARIES picofuse-objc-foundation
)

# Threads and cores.
objc_test(foundation_007
    foundation_007/main.m
    LIBRARIES picofuse-objc-foundation
)

# Numbers.
objc_test(foundation_008
    foundation_008/main.m
    LIBRARIES picofuse-objc-foundation
)

# Null.
objc_test(foundation_009
    foundation_009/main.m
    LIBRARIES picofuse-objc-foundation
)

# Floating point numbers which can't be integers.
foreach(_case nan inf minus_inf limit minus_limit)
    objc_panic_test(foundation_010_${_case}
        "-.NXNumberFloat64. value is out of range for an integer"
        foundation_010/main.m
        DEFINITIONS CASE_${_case}
        LIBRARIES picofuse-objc-foundation
    )
endforeach()

# Constant strings.
objc_test(foundation_011
    foundation_011/main.m
    LIBRARIES picofuse-objc-foundation
)

# Nothing other than a constant string refers to Foundation.
objc_test(foundation_012
    foundation_012/main.m
    LIBRARIES picofuse-objc-foundation
)

# Strings, and formats.
objc_test(foundation_013
    foundation_013/main.m
    LIBRARIES picofuse-objc-foundation
)

# Mutable strings.
objc_test(foundation_014
    foundation_014/main.m
    LIBRARIES picofuse-objc-foundation
)

# Descriptions.
objc_test(foundation_015
    foundation_015/main.m
    LIBRARIES picofuse-objc-foundation
)

# Comparing, searching and changing strings.
objc_test(foundation_016
    foundation_016/main.m
    LIBRARIES picofuse-objc-foundation
)

# Streams.
objc_test(foundation_017
    foundation_017/main.m
    LIBRARIES picofuse-objc-foundation
)

# Hashes of streams.
objc_test(foundation_018
    foundation_018/main.m
    LIBRARIES picofuse-objc-foundation
)

# Scanners.
objc_test(foundation_019
    foundation_019/main.m
    LIBRARIES picofuse-objc-foundation
)

# Dates.
objc_test(foundation_020
    foundation_020/main.m
    LIBRARIES picofuse-objc-foundation
)

# Numbers and strings from strings.
objc_test(foundation_021
    foundation_021/main.m
    LIBRARIES picofuse-objc-foundation
)

# Durations and dates from strings.
objc_test(foundation_022
    foundation_022/main.m
    LIBRARIES picofuse-objc-foundation
)

# Arrays.
objc_test(foundation_023
    foundation_023/main.m
    LIBRARIES picofuse-objc-foundation
)

# Hashes and copies.
objc_test(foundation_024
    foundation_024/main.m
    LIBRARIES picofuse-objc-foundation
)

# Maps, with thousands of entries, which takes about 10 seconds on an RP2040
objc_test(foundation_025
    foundation_025/main.m
    LIBRARIES picofuse-objc-foundation
    TESTRUNNER_TIMEOUT 30
)

# Logging.
objc_test(foundation_026
    foundation_026/main.m
    foundation_026/release.m
    LIBRARIES picofuse-objc-foundation
)

# Data.
objc_test(foundation_027
    foundation_027/main.m
    LIBRARIES picofuse-objc-foundation
)

# for...in loops over arrays and maps.
objc_test(foundation_028
    foundation_028/main.m
    LIBRARIES picofuse-objc-foundation
)

# Adding, removing or sorting objects in a for...in loop panics.
foreach(_case array_append array_remove array_remove_only array_sort map_add map_remove
              map_remove_only map_remove_rest)
    objc_panic_test(foundation_029_${_case}
        "Collection changed while it was being enumerated"
        foundation_029/main.m
        DEFINITIONS CASE_${_case}
        LIBRARIES picofuse-objc-foundation
    )
endforeach()

# NXArray subarrays, joining and sorting, and comparing numbers.
objc_test(foundation_030
    foundation_030/main.m
    LIBRARIES picofuse-objc-foundation
)

# Splitting strings by a separator, and into words.
objc_test(foundation_031
    foundation_031/main.m
    LIBRARIES picofuse-objc-foundation
)

# Locks, conditions, wait groups and atomics, across threads.
objc_test(foundation_032
    foundation_032/main.m
    LIBRARIES picofuse-objc-foundation
)

# Misusing a wait group panics.
objc_panic_test(foundation_033_done "-.NXWaitGroup done. the count is already zero"
    foundation_033/main.m
    DEFINITIONS CASE_done
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_033_add "-.NXWaitGroup add:. can't add -1"
    foundation_033/main.m
    DEFINITIONS CASE_add
    LIBRARIES picofuse-objc-foundation
)

# Arrays and maps used across threads in ways which aren't misuse.
objc_test(foundation_034
    foundation_034/main.m
    LIBRARIES picofuse-objc-foundation
)

# Arrays, maps, mutable strings and data changed by two threads at once, read while
# another thread changes them, or changed in the middle of a change, panic.
objc_panic_test(foundation_035_array_two_threads "-.NXArray insertObject:atIndex:. changed by two threads at once"
    foundation_035/main.m
    DEFINITIONS CASE_array_two_threads
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_array_read "-.NXArray count. used while another thread changes it"
    foundation_035/main.m
    DEFINITIONS CASE_array_read
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_array_nested "-.NXArray insertObject:atIndex:. changed while it was being changed"
    foundation_035/main.m
    DEFINITIONS CASE_array_nested
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_map_two_threads "-.NXMap setObject:forKey:. changed by two threads at once"
    foundation_035/main.m
    DEFINITIONS CASE_map_two_threads
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_map_read "-.NXMap objectForKey:. used while another thread changes it"
    foundation_035/main.m
    DEFINITIONS CASE_map_read
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_map_nested "-.NXMap removeObjectForKey:. changed while it was being changed"
    foundation_035/main.m
    DEFINITIONS CASE_map_nested
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_array_equal_other "-.NXArray isEqual:. used while another thread changes it"
    foundation_035/main.m
    DEFINITIONS CASE_array_equal_other
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_map_equal_other "-.NXMap isEqual:. used while another thread changes it"
    foundation_035/main.m
    DEFINITIONS CASE_map_equal_other
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_map_remove_all "-.NXMap removeAllObjects. changed by two threads at once"
    foundation_035/main.m
    DEFINITIONS CASE_map_remove_all
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_string_two_threads "-.NXMutableString appendCString:. changed by two threads at once"
    foundation_035/main.m
    DEFINITIONS CASE_string_two_threads
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_string_read "-.NXMutableString length. used while another thread changes it"
    foundation_035/main.m
    DEFINITIONS CASE_string_read
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_data_two_threads "-.NXData appendBytes:length:. changed by two threads at once"
    foundation_035/main.m
    DEFINITIONS CASE_data_two_threads
    LIBRARIES picofuse-objc-foundation
)
objc_panic_test(foundation_035_data_read "-.NXData length. used while another thread changes it"
    foundation_035/main.m
    DEFINITIONS CASE_data_read
    LIBRARIES picofuse-objc-foundation
)

# Archiving objects as JSON.
objc_test(foundation_036
    foundation_036/main.m
    LIBRARIES picofuse-objc-foundation
)

# Archiving objects as binary.
objc_test(foundation_037
    foundation_037/main.m
    LIBRARIES picofuse-objc-foundation
)

# +new, maps from arrays of objects and keys, and data from strings.
objc_test(foundation_038
    foundation_038/main.m
    LIBRARIES picofuse-objc-foundation
)

# NXEnvironment and NXArgument: flags of every type, defaults and errors
objc_test(foundation_039
    foundation_039/main.m
    LIBRARIES picofuse-objc-foundation
)

# NXColor: made from parts, hexadecimal and picofuse's colors, its parts, opacity,
# equality and description
objc_test(foundation_040
    foundation_040/main.m
    LIBRARIES picofuse-objc-foundation
)

###############################################################################
# Application

# NXRunLoop and NXApplication: events across workers, delegates, and shutting down.
objc_test(application_001
    application_001/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application
)

# NXTimer as an event source of the application, with HID.
objc_test(application_002
    application_002/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application
)

# NXDigitalOutput and NXDigitalInput, which are pins, where there's GPIO
objc_test(application_005
    application_005/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application
)

# NXAnalogInput: the temperature sensor and an ADC channel, where there's an ADC
objc_test(application_006
    application_006/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application
)

# NXSerialPort and NXStreamSource: a pseudo-terminal on a host, a UART's pins on a Pico
objc_test(application_007
    application_007/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application
)

# NXLight: the board's LED, a pin which is on or off, and one driven by PWM, read back
# where the pin is wired to an input, and a blink while the application runs
objc_test(application_008
    application_008/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application
)

# NXAudioPlayer: an MP3 played, again and stopped, and what isn't one, through SDL's
# dummy driver on a host, or a Pimoroni Pico Audio Pack on a Pico - see audio_001/main.m
objc_test(audio_001
    audio_001/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-audio
              picofuse-objc-devices
    TESTRUNNER_TIMEOUT 60
)

# NXAudioVoice: waves and samples, their settings, eight at most, and a voice
# deallocated while it releases - see audio_002/main.m
objc_test(audio_002
    audio_002/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-audio
              picofuse-objc-devices
    TESTRUNNER_TIMEOUT 30
)

# NXBuzzer: tones on a Presto's piezo, or GP2 on a Pico - see application_009/main.m
objc_test(application_009
    application_009/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application
)
if(PICO_BOARD STREQUAL "pimoroni_presto")
    target_compile_definitions(application_009 PRIVATE BUZZER_PIN=43)
endif()

# A framework's poll function, from NXApplicationAddPoll(), only on the main worker,
# with workers on every core - see application_010/main.m
objc_test(application_010
    application_010/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application
)

# LinuxInput: Linux input events through a named pipe, as NXKeyEvents and NXMoveEvents
objc_test(devices_001
    devices_001/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-devices
)

# WaveshareEPaper75HD and WaveshareEPaper97: Waveshare's e-paper HATs, where there's
# SPI0 on Linux, and neither elsewhere
objc_test(devices_003
    devices_003/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-devices
)

# NXDisplay and NXGraphicsContext: drawing on a hidden SDL window, where there's SDL
objc_test(graphics_001
    graphics_001/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-graphics
              PkgConfig::PICOFUSE_DEV
)

# NXGraphicsContext: JPEGs drawn from a stream, fitted and centered in a rectangle - see
# graphics_002/main.m
objc_test(graphics_002
    graphics_002/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-graphics
)

# SDLWindow: keys and the mouse on a hidden window as NXKeyEvents and NXMoveEvents,
# quitting, and changing its target while its events are queued, where there's SDL. It
# uses SDL directly on a host, so it's only built where SDL is, and on a board it's
# only a window which can't be made.
if(CMAKE_CROSSCOMPILING)
    objc_test(devices_002
        devices_002/main.m
        LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-devices
    )
else()
    pkg_check_modules(TEST_SDL3 QUIET IMPORTED_TARGET sdl3)
    if(TEST_SDL3_FOUND)
        objc_test(devices_002
            devices_002/main.m
            LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-devices
                      PkgConfig::TEST_SDL3
        )
    endif()
endif()

# NXWirelessNetwork and NXNetworkInterface: named networks, country codes, and the
# one radio, which is nil on a host, and on a Pico with Wi-Fi, a scan
objc_test(network_001
    network_001/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-network
    TESTRUNNER_TIMEOUT 60
)

# NXNetworkInterface as an access point, started and stopped, on a Pico with Wi-Fi
objc_test(network_002
    network_002/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-network
    TESTRUNNER_TIMEOUT 60
)

# NXNetworkTime: one at a time, a target, and the time from time.cloudflare.com by
# its name, where there's a network
objc_test(network_003
    network_003/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-network
    TESTRUNNER_TIMEOUT 30
)

# NXNetworkResolver: the one resolver, attached; an address and localhost, which need
# no network, example.com, and a name which isn't there, as events
objc_test(network_004
    network_004/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-network
    TESTRUNNER_TIMEOUT 30
)

# NXNetworkConnection and NXNetworkListener: on a host, over loopback, a connection by
# name, its events in order, the one accepted, and one refused; on a Pico, which has
# no loopback, the arguments and a listener
objc_test(network_005
    network_005/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-network
    TESTRUNNER_TIMEOUT 30
)

# NXNetworkConnection's timeout: set, and a connection to an address which doesn't
# answer ending well before picofuse's default
objc_test(network_006
    network_006/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-network
    TESTRUNNER_TIMEOUT 30
)

# A real connection, by name, to Cloudflare's web server, joining Wi-Fi first on a
# Pico, with WIFI_SSID and WIFI_PASSWORD from the build's environment
objc_test(network_007
    network_007/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-network
    TESTRUNNER_TIMEOUT 60
)
foreach(_var WIFI_SSID WIFI_PASSWORD)
    if(NOT "$ENV{${_var}}" STREQUAL "")
        # As a C string, with its backslashes and quotes escaped
        string(REPLACE "\\" "\\\\" _value "$ENV{${_var}}")
        string(REPLACE "\"" "\\\"" _value "${_value}")
        target_compile_definitions(network_007 PRIVATE ${_var}="${_value}")
    endif()
endforeach()

# NXVolume and NXFileManager: volumes in memory and, on a host, on a disk image, and the
# tree - see filesystem_001/main.m
objc_test(filesystem_001
    filesystem_001/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-filesystem
)

# NXApplicationFeatureFiles: NXApplicationMain makes the file manager, which the delegate
# mounts a volume on - see filesystem_002/main.m
objc_executable(filesystem_002
    filesystem_002/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-filesystem
)
if(CMAKE_CROSSCOMPILING)
    add_test(NAME filesystem_002
        COMMAND ${TESTRUNNER} --timeout 30 ${_runner}
                $<TARGET_FILE:filesystem_002>)
    set_tests_properties(filesystem_002 PROPERTIES RESOURCE_LOCK board)
else()
    objc_test_add(filesystem_002 $<TARGET_FILE:filesystem_002>)
endif()

# The devices JSON's volumes, which the file manager mounts - see filesystem_003/main.m
objc_executable(filesystem_003
    filesystem_003/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-devices
              picofuse-objc-filesystem
)
if(PICO_BOARD STREQUAL "pimoroni_presto")
    target_compile_definitions(filesystem_003 PRIVATE PRESTO_SD) # "sd" is the slot's
endif()
if(CMAKE_CROSSCOMPILING)
    add_test(NAME filesystem_003
        COMMAND ${TESTRUNNER} --timeout 30 ${_runner}
                $<TARGET_FILE:filesystem_003>)
    set_tests_properties(filesystem_003 PROPERTIES RESOURCE_LOCK board)
else()
    objc_test_add(filesystem_003 $<TARGET_FILE:filesystem_003>)
endif()

# The devices JSON's "audio": the first sound output of a list which can be had - see
# devices_004/main.m
objc_executable(devices_004
    devices_004/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application picofuse-objc-devices
              picofuse-objc-audio
)
if(CMAKE_CROSSCOMPILING)
    add_test(NAME devices_004
        COMMAND ${TESTRUNNER} --timeout 30 ${_runner}
                $<TARGET_FILE:devices_004>)
    set_tests_properties(devices_004 PROPERTIES RESOURCE_LOCK board)
else()
    objc_test_add(devices_004 $<TARGET_FILE:devices_004>)
endif()

# NXApplicationMain: the command line, its features, --help, a bad flag, a class which
# isn't a delegate, and on a host, a signal which terminates it. The last argument says
# what's expected, and a Pico has no command line.
objc_executable(application_003
    application_003/main.m
    LIBRARIES picofuse-objc-foundation picofuse-objc-application
)
if(CMAKE_CROSSCOMPILING)
    # It runs for longer than the watchdog's timeout, so than the runner waits for
    add_test(NAME application_003
        COMMAND ${TESTRUNNER} --timeout 30 ${_runner}
                $<TARGET_FILE:application_003>)
    set_tests_properties(application_003 PROPERTIES RESOURCE_LOCK board)
else()
    objc_test_add(application_003 $<TARGET_FILE:application_003> --count=4 one)
    objc_test_add(application_003_help $<TARGET_FILE:application_003> --help)
    objc_test_add(application_003_bad $<TARGET_FILE:application_003> --count=abc)
    objc_test_add(application_003_other $<TARGET_FILE:application_003> other)
endif()

# The watchdog restarts a device whose run loop stops, and the delegate is told. Only a
# Pico has a watchdog to test, and the restart takes its timeout, about 8s, so longer
# than the runner waits for.
if(CMAKE_CROSSCOMPILING)
    objc_executable(application_004
        application_004/main.m
        LIBRARIES picofuse-objc-foundation picofuse-objc-application
    )
    add_test(NAME application_004
        COMMAND ${TESTRUNNER} --timeout 30 ${_runner}
                $<TARGET_FILE:application_004>)
    set_tests_properties(application_004 PROPERTIES RESOURCE_LOCK board)
endif()

# The examples, each built from its source against this build's frameworks, as it
# isn't otherwise built until it's installed, so an example which doesn't build any
# more fails the build. Each one is in a directory of examples/ of its own, and is built
# from each .m in it, linked with the frameworks its CMakeLists.txt names with
# FRAMEWORKS. Installed, they're built from the installation too, for a release (see
# .github/workflows/build.yaml). On a host, helloworld runs. Each is built in examples/
# of the build directory, by its own name, such as build/examples/bricks. One with JSON
# files of devices, such as bricks, has the devices one describes, as
# picofuse_objc_executable() does (see cmake/picofuse_objc_devices.cmake): the one DEVICES
# names, or else host.json on a host, or the first for the board.
# They're found again, and each CMakeLists.txt read again, when either changes.
file(GLOB _examples CONFIGURE_DEPENDS LIST_DIRECTORIES true
     RELATIVE ${PROJECT_SOURCE_DIR}/examples ${PROJECT_SOURCE_DIR}/examples/*)
foreach(_example IN LISTS _examples)
    set(_dir ${PROJECT_SOURCE_DIR}/examples/${_example})
    if(NOT EXISTS ${_dir}/main.m)
        continue()
    endif()
    set(_libraries picofuse-objc-foundation picofuse-objc-application)
    set(_frameworks)
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${_dir}/CMakeLists.txt)
    file(READ ${_dir}/CMakeLists.txt _cmake)
    if(_cmake MATCHES "FRAMEWORKS([A-Za-z ]+)\\)")
        string(REGEX MATCHALL "[A-Za-z]+" _frameworks "${CMAKE_MATCH_1}")
        foreach(_framework IN LISTS _frameworks)
            string(TOLOWER ${_framework} _framework)
            list(APPEND _libraries picofuse-objc-${_framework})
        endforeach()
    endif()
    file(GLOB _sources CONFIGURE_DEPENDS ${_dir}/*.m)
    objc_executable(example_${_example} ${_sources} LIBRARIES ${_libraries})
    if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
        target_link_libraries(example_${_example} PRIVATE m) # as picofuse_objc_executable()
    endif()
    set_target_properties(example_${_example} PROPERTIES
        OUTPUT_NAME ${_example}
        RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/examples)
    # Its devices, from the JSON file DEVICES names, or else host.json on a host, or the
    # first for the board
    set(_devices "")
    if(DEVICES OR NOT PICO_BOARD)
        picofuse_objc_devices_file(${_dir} _devices)
    endif()
    if(NOT _devices AND NOT DEVICES)
        file(GLOB _files CONFIGURE_DEPENDS ${_dir}/*.json)
        list(SORT _files)
        foreach(_file IN LISTS _files)
            _picofuse_objc_devices_read(${_file} _json _board)
            if(NOT _devices AND "${_board}" STREQUAL "${PICO_BOARD}")
                set(_devices ${_file})
            endif()
        endforeach()
    endif()
    if(_devices)
        picofuse_objc_devices(example_${_example} ${_devices})
    endif()
    picofuse_objc_link_managers(example_${_example} ${_frameworks})
    # Files it builds in, as its CMakeLists.txt does with picofuse_objc_embed()
    string(REGEX MATCHALL "picofuse_objc_embed\\([A-Za-z0-9_]+ +[^ )]+\\)" _embeds "${_cmake}")
    foreach(_embed IN LISTS _embeds)
        string(REGEX REPLACE "^picofuse_objc_embed\\([A-Za-z0-9_]+ +([^ )]+)\\)$" "\\1" _file "${_embed}")
        picofuse_objc_embed(example_${_example} "${_dir}/${_file}")
    endforeach()
endforeach()
if(NOT CMAKE_CROSSCOMPILING)
    add_test(NAME example_helloworld COMMAND example_helloworld)
    set_tests_properties(example_helloworld PROPERTIES PASS_REGULAR_EXPRESSION "Hello world")
endif()
