# picofuse_objc_devices.cmake: the devices a program's built for, described in a JSON
# file beside its sources, which DEVICES names: such as presto for presto.json, or
# host.json without it. The file has the board, if it isn't for the host, and the
# devices which NXDeviceManager makes, with their settings:
#
#   { "board": "pimoroni_presto",
#     "display": { "@class": "PimoroniPresto", "size": 480, "clock": 200 } }
#
# Each device is a JSON object, whose "@class" is its class, and whose other keys are
# its settings. A list of them is several to choose from, of which the first which can
# be had is used, such as a window, or else the whole screen, on a host. Only the
# classes it names are linked. Included by picofuse_objc.cmake.

# The JSON file, beside the program's sources, by its name without .json, or for a
# program without one, such as helloworld, the board, such as pico_w. Without it,
# it's host.json, for the host.
set(DEVICES "" CACHE STRING "The devices, as the name of a JSON file beside the program, or a board")

# _picofuse_objc_devices_classes(<json> <variable>)
#
# Appends every "@class" in a JSON value, at any depth, to <variable>.
function(_picofuse_objc_devices_classes JSON VARIABLE)
    set(_classes ${${VARIABLE}})
    string(JSON _type TYPE "${JSON}")
    if(_type STREQUAL "OBJECT" OR _type STREQUAL "ARRAY")
        string(JSON _length LENGTH "${JSON}")
        if(_length GREATER 0)
            math(EXPR _last "${_length} - 1")
            foreach(_index RANGE ${_last})
                set(_key ${_index})
                if(_type STREQUAL "OBJECT")
                    string(JSON _key MEMBER "${JSON}" ${_index})
                endif()
                string(JSON _value GET "${JSON}" "${_key}")
                string(JSON _value_type TYPE "${JSON}" "${_key}")
                if(_key STREQUAL "@class" AND _type STREQUAL "OBJECT")
                    if(NOT _value_type STREQUAL "STRING" OR NOT _value MATCHES "^[A-Za-z_][A-Za-z0-9_]*$")
                        message(FATAL_ERROR "\"@class\": ${_value} isn't a class's name")
                    endif()
                    list(APPEND _classes ${_value})
                elseif(_value_type STREQUAL "OBJECT" OR _value_type STREQUAL "ARRAY")
                    _picofuse_objc_devices_classes("${_value}" _classes)
                endif()
            endforeach()
        endif()
    endif()
    set(${VARIABLE} ${_classes} PARENT_SCOPE)
endfunction()

# _picofuse_objc_devices_read(<file> <json> <board>)
#
# Reads a JSON file into <json>, and its "board" into <board>, or "" for the host, or
# fails if it isn't a JSON object.
function(_picofuse_objc_devices_read FILE JSON BOARD)
    file(READ "${FILE}" _json)
    string(JSON _type ERROR_VARIABLE _error TYPE "${_json}")
    if(_error)
        message(FATAL_ERROR "${FILE} isn't JSON: ${_error}")
    elseif(NOT _type STREQUAL "OBJECT")
        message(FATAL_ERROR "${FILE} isn't a JSON object")
    endif()
    string(JSON _board ERROR_VARIABLE _error GET "${_json}" board)
    if(_error)
        set(_board "")
    endif()
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${FILE}")
    set(${JSON} "${_json}" PARENT_SCOPE)
    set(${BOARD} "${_board}" PARENT_SCOPE)
endfunction()

# picofuse_objc_devices_board(<variable>)
#
# Sets <variable> to the board DEVICES is for, or "" for the host: its file's "board",
# beside the sources, or in a directory below, for a build of several programs, such
# as the examples, or else DEVICES itself, if picofuse is installed for a board of that
# name.
function(picofuse_objc_devices_board VARIABLE)
    set(_board "")
    if(DEVICES)
        set(_file "${CMAKE_CURRENT_SOURCE_DIR}/${DEVICES}.json")
        if(NOT EXISTS "${_file}")
            file(GLOB _files "${CMAKE_CURRENT_SOURCE_DIR}/*/${DEVICES}.json")
            list(SORT _files)
            list(LENGTH _files _count)
            if(_count GREATER 0)
                list(GET _files 0 _file)
            endif()
        endif()
        if(EXISTS "${_file}")
            _picofuse_objc_devices_read("${_file}" _json _board)
        elseif(EXISTS "${PICOFUSE_PREFIX}/lib/${DEVICES}/pkgconfig")
            set(_board "${DEVICES}")
        else()
            message(FATAL_ERROR "DEVICES is ${DEVICES}, but there's no ${DEVICES}.json, and "
                "picofuse isn't installed for a board of that name in ${PICOFUSE_PREFIX}")
        endif()
    endif()
    set(${VARIABLE} "${_board}" PARENT_SCOPE)
endfunction()

# picofuse_objc_devices_file(<directory> <variable>)
#
# Sets <variable> to the program's file DEVICES names in <directory>, or host.json
# without it, or "" if it hasn't one.
function(picofuse_objc_devices_file DIRECTORY VARIABLE)
    set(_name "${DEVICES}")
    if(NOT _name)
        set(_name host)
    endif()
    set(_file "${DIRECTORY}/${_name}.json")
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${_file}")
    if(NOT EXISTS "${_file}")
        set(_file "")
    endif()
    set(${VARIABLE} "${_file}" PARENT_SCOPE)
endfunction()

# picofuse_objc_devices(<target> <file>)
#
# Adds a source to <target> which registers the devices <file> describes with
# NXDeviceManager, and references the classes it names, so they're linked. Its board
# has to be PICO_BOARD, the one being built for. <target> links the Devices framework,
# and is built with NXApplicationFeatureDevices.
function(picofuse_objc_devices TARGET FILE)
    _picofuse_objc_devices_read("${FILE}" _json _board)
    get_filename_component(_name "${FILE}" NAME)
    if(NOT "${_board}" STREQUAL "${PICO_BOARD}")
        set(_for "the host")
        if(PICO_BOARD)
            set(_for "${PICO_BOARD}")
        endif()
        set(_its "the host")
        if(_board)
            set(_its "${_board}")
        endif()
        message(FATAL_ERROR "${TARGET}: ${_name} is for ${_its}, but this is built for ${_for}")
    endif()

    # Its volumes in flash, checked against the program as it's linked
    if(PICO_BOARD)
        _picofuse_objc_devices_flash(${TARGET} "${_json}" "${_name}")
    endif()

    # The classes it names, each once
    set(_classes)
    _picofuse_objc_devices_classes("${_json}" _classes)
    list(REMOVE_DUPLICATES _classes)

    # The source: the JSON as a string, registered from a constructor, before main(),
    # and a function which is kept, though it's never called, which references the
    # classes, so they're linked
    string(REPLACE "\\" "\\\\" _json "${_json}")
    string(REPLACE "\"" "\\\"" _json "${_json}")
    string(REPLACE "\n" "\\n\"\n    \"" _json "${_json}")
    set(_source "// Generated by picofuse_objc_devices() for ${TARGET}, from ${_name}\n")
    string(APPEND _source "#include <Devices/Devices.h>\n\n")
    string(APPEND _source "static const char _devices[] =\n    \"${_json}\";\n\n")
    string(APPEND _source "__attribute__((used)) static void _link_classes(void) {\n")
    foreach(_class IN LISTS _classes)
        string(APPEND _source "  (void)[${_class} class];\n")
    endforeach()
    string(APPEND _source "}\n\n__attribute__((constructor)) static void _register_devices(void) {\n")
    string(APPEND _source "  NXDeviceManagerRegister(\"${_name}\", _devices);\n}\n")
    set(_generated "${CMAKE_CURRENT_BINARY_DIR}/${TARGET}_devices.m")
    set(_existing)
    if(EXISTS "${_generated}")
        file(READ "${_generated}" _existing)
    endif()
    if(NOT _existing STREQUAL _source)
        file(WRITE "${_generated}" "${_source}")
    endif()
    target_sources(${TARGET} PRIVATE "${_generated}")
    list(JOIN _classes " " _classes_text)
    message(STATUS "${TARGET}: devices from ${_name}: ${_classes_text}")
endfunction()

# _picofuse_objc_devices_flash(<target> <json> <name>)
#
# On a board, fails <target>'s link if its "volumes" in flash, each a whole number of
# 4 KB sectors, as hw_block_init_flash() makes them, don't fit in flash beside the
# program, which ends on a sector too: a linker script of its own, with the
# board's FLASH region and the program's end, from the SDK's.
function(_picofuse_objc_devices_flash TARGET JSON NAME)
    string(JSON _volumes ERROR_VARIABLE _error GET "${JSON}" volumes)
    string(JSON _type ERROR_VARIABLE _error TYPE "${JSON}" volumes)
    if(_error OR NOT _type STREQUAL "OBJECT")
        return()
    endif()
    set(_bytes 0)
    string(JSON _length LENGTH "${_volumes}")
    if(_length GREATER 0)
        math(EXPR _last "${_length} - 1")
        foreach(_index RANGE ${_last})
            string(JSON _key MEMBER "${_volumes}" ${_index})
            string(JSON _flash ERROR_VARIABLE _error GET "${_volumes}" "${_key}" flash)
            string(JSON _flash_type ERROR_VARIABLE _type_error TYPE "${_volumes}" "${_key}" flash)
            # A whole number written as a float, such as 4194304.0 or 4.194304e6, which
            # NXVolume takes too, comes back as 4194304.0
            if(NOT _error AND _flash_type STREQUAL "NUMBER" AND _flash MATCHES "^([0-9]+)\\.0*$")
                set(_flash "${CMAKE_MATCH_1}")
            endif()
            if(NOT _error AND _flash_type STREQUAL "NUMBER" AND NOT _flash MATCHES "^[0-9]+$")
                message(FATAL_ERROR "${NAME}: volume \"${_key}\" has flash ${_flash}, not a whole number of bytes")
            endif()
            if(NOT _error AND _flash MATCHES "^[0-9]+$")
                math(EXPR _bytes "${_bytes} + ${_flash} / 4096 * 4096")
            endif()
        endforeach()
    endif()
    if(_bytes EQUAL 0)
        return()
    endif()
    set(_script "/* Generated by picofuse_objc_devices() for ${TARGET}, from ${NAME} */\n")
    string(APPEND _script "ASSERT(ALIGN(__flash_binary_end - ORIGIN(FLASH), 4096) + ${_bytes} <= LENGTH(FLASH),\n")
    string(APPEND _script "       \"${TARGET}: the volumes in flash in ${NAME}, ${_bytes} bytes, don't fit beside the program\");\n")
    set(_generated "${CMAKE_CURRENT_BINARY_DIR}/${TARGET}_flash.ld")
    file(CONFIGURE OUTPUT "${_generated}" CONTENT "${_script}" @ONLY)
    # Given to the linker as an input, so it's read as well as the SDK's
    target_link_options(${TARGET} PRIVATE "${_generated}")
    set_property(TARGET ${TARGET} APPEND PROPERTY LINK_DEPENDS "${_generated}")
endfunction()

# picofuse_objc_link_managers(<target> <framework> ... [FILESYSTEMS <filesystem> ...])
#
# Links the managers NXApplicationMain finds by name, which nothing else references, of
# the frameworks a target has: Filesystem's NXFileManager, for NXApplicationFeatureFiles.
# They're kept by a function which is never called. Devices' NXDeviceManager is kept by
# its devices' source, from picofuse_objc_devices(). With Filesystem, it links the
# filesystems a board's volumes can have, fat and littlefs: FILESYSTEMS, or else
# LittleFS, for flash, and FAT as well on a board with a card slot, the Presto. A
# host has both.
function(picofuse_objc_link_managers TARGET)
    cmake_parse_arguments(_ARG "" "" "FILESYSTEMS" ${ARGN})
    set(_filesystem FALSE)
    set(_classes)
    foreach(_framework IN LISTS _ARG_UNPARSED_ARGUMENTS)
        string(TOLOWER "${_framework}" _framework)
        if(_framework STREQUAL "filesystem")
            list(APPEND _classes "Filesystem/Filesystem.h:NXFileManager")
            set(_filesystem TRUE)
        endif()
    endforeach()
    if(_ARG_FILESYSTEMS AND NOT _filesystem)
        message(FATAL_ERROR "picofuse_objc_executable: FILESYSTEMS needs FRAMEWORKS Filesystem")
    endif()
    if(NOT _classes)
        return()
    endif()

    # FS_VOLUME_LINK_FAT() or FS_VOLUME_LINK_LITTLEFS() for each filesystem
    set(_filesystems ${_ARG_FILESYSTEMS})
    if(NOT _filesystems)
        set(_filesystems littlefs)
        if(PICOFUSE_TARGET STREQUAL "pimoroni_presto")
            list(APPEND _filesystems fat)
        endif()
    endif()
    # Each once, as a second FS_VOLUME_LINK_FAT() wouldn't compile
    string(TOLOWER "${_filesystems}" _filesystems)
    list(REMOVE_DUPLICATES _filesystems)
    set(_links)
    foreach(_fs IN LISTS _filesystems)
        if(NOT _fs MATCHES "^(fat|littlefs)$")
            message(FATAL_ERROR "picofuse_objc_executable: FILESYSTEMS are fat or littlefs, not ${_fs}")
        endif()
        string(TOUPPER "${_fs}" _fs)
        string(APPEND _links "FS_VOLUME_LINK_${_fs}();\n")
    endforeach()
    set(_source "// Generated by picofuse_objc_link_managers() for ${TARGET}\n")
    set(_body)
    foreach(_class IN LISTS _classes)
        string(REPLACE ":" ";" _class "${_class}")
        list(GET _class 0 _header)
        list(GET _class 1 _name)
        string(APPEND _source "#include <${_header}>\n")
        string(APPEND _body "  (void)[${_name} class];\n")
    endforeach()
    string(APPEND _source "\n${_links}")
    string(APPEND _source "\n__attribute__((used)) static void _link_managers(void) {\n")
    string(APPEND _source "${_body}}\n")
    set(_generated "${CMAKE_CURRENT_BINARY_DIR}/${TARGET}_managers.m")
    file(CONFIGURE OUTPUT "${_generated}" CONTENT "${_source}" @ONLY)
    target_sources(${TARGET} PRIVATE "${_generated}")
endfunction()
