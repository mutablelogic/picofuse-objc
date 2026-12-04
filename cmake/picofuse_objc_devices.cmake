# picofuse_objc_devices.cmake: embeds the description of the devices a program's built
# for, in JSON, which NXDeviceManager makes, and links the classes it names, and no
# others. Included by picofuse_objc.cmake, whose picofuse_objc_executable() calls
# picofuse_objc_devices() for a program with a devices.json beside its sources.
#
# The description is in layers, each merged over the one before when the program runs
# (see NXDeviceManager.h):
#   1. the shipped description of the display PICO_DISPLAY names, from devices/
#   2. the program's devices.json
#   3. the file PICO_DEVICES names, for this hardware, such as a panel's VCOM
# Each device is a JSON object, whose "@class" is its class, and whose other keys are
# its settings, such as { "display": { "@class": "PimoroniInkyPack", "partial": 20 } }.

# The display attached, with picofuse's names: presto, picodisplay114, picodisplay280
# or inkypack on a board, and waveshare750-mono, waveshare970-gray4, waveshare970-mono,
# sdl or drm on a host, each a file in devices/. With several, the first which can be
# had is used. Without one, it's a Presto on its own board, a Pico Display Pack on any
# other, and on a host a window, or else the whole screen.
set(PICO_DISPLAY "" CACHE STRING "The display attached, which NXDeviceManager makes")

# A file of devices for this hardware, merged over the program's own
set(PICO_DEVICES "" CACHE FILEPATH "A JSON file of devices, merged over the program's")

# The shipped descriptions: beside this file, in the source and when it's installed
get_filename_component(_picofuse_objc_devices_dir "${CMAKE_CURRENT_LIST_DIR}/../devices" ABSOLUTE)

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

# _picofuse_objc_devices_read(<file> <variable>)
#
# Reads a JSON file into <variable>, or fails if it isn't a JSON object.
function(_picofuse_objc_devices_read FILE VARIABLE)
    if(NOT EXISTS "${FILE}")
        message(FATAL_ERROR "There's no ${FILE}")
    endif()
    file(READ "${FILE}" _json)
    string(JSON _type ERROR_VARIABLE _error TYPE "${_json}")
    if(_error)
        message(FATAL_ERROR "${FILE} isn't JSON: ${_error}")
    elseif(NOT _type STREQUAL "OBJECT")
        message(FATAL_ERROR "${FILE} isn't a JSON object")
    endif()
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${FILE}")
    set(${VARIABLE} "${_json}" PARENT_SCOPE)
endfunction()

# picofuse_objc_devices(<target> <file>)
#
# Adds a source to <target> which registers the layers of its description with
# NXDeviceManager: the shipped description of PICO_DISPLAY's display, or the default,
# the program's own <file>, and PICO_DEVICES, and references the classes they name, so
# they're linked. <target> links the Devices framework, and is built with
# NXApplicationFeatureDevices.
function(picofuse_objc_devices TARGET FILE)
    set(_names ${PICO_DISPLAY})
    if(NOT _names)
        if(PICO_BOARD STREQUAL "pimoroni_presto")
            set(_names presto)
        elseif(PICO_BOARD)
            set(_names picodisplay114)
        else()
            set(_names sdl drm)
        endif()
    endif()

    # The shipped descriptions, which are one layer: with several, their displays are
    # an array, of which the first which can be had is used
    file(GLOB _shipped RELATIVE "${_picofuse_objc_devices_dir}" "${_picofuse_objc_devices_dir}/*.json")
    string(REPLACE ".json" "" _shipped "${_shipped}")
    set(_base "{}")
    set(_displays "[]")
    set(_count 0)
    foreach(_name IN LISTS _names)
        if(NOT _name IN_LIST _shipped)
            list(JOIN _shipped ", " _shipped)
            message(FATAL_ERROR "${TARGET}: PICO_DISPLAY has ${_name}, which isn't one of ${_shipped}")
        endif()
        _picofuse_objc_devices_read("${_picofuse_objc_devices_dir}/${_name}.json" _json)
        string(JSON _length LENGTH "${_json}")
        math(EXPR _last "${_length} - 1")
        foreach(_index RANGE ${_last})
            string(JSON _key MEMBER "${_json}" ${_index})
            string(JSON _value GET "${_json}" "${_key}")
            string(JSON _type TYPE "${_json}" "${_key}")
            if(NOT _type STREQUAL "OBJECT")
                message(FATAL_ERROR "${_name}.json: ${_key} isn't a device, a JSON object")
            elseif(_key STREQUAL "display")
                string(JSON _displays SET "${_displays}" ${_count} "${_value}")
                math(EXPR _count "${_count} + 1")
            else()
                string(JSON _base SET "${_base}" "${_key}" "${_value}")
            endif()
        endforeach()
    endforeach()
    if(_count EQUAL 1)
        string(JSON _displays GET "${_displays}" 0)
    endif()
    if(_count GREATER 0)
        string(JSON _base SET "${_base}" display "${_displays}")
    endif()
    list(JOIN _names " " _names_text)

    # Each layer, and where it's from, as _layer_<n> and _name_<n>: not a list, as JSON
    # can have semicolons and brackets
    set(_layer_0 "${_base}")
    set(_name_0 "PICO_DISPLAY=${_names_text}")
    _picofuse_objc_devices_read("${FILE}" _layer_1)
    get_filename_component(_name_1 "${FILE}" NAME)
    set(_layers 2)
    if(PICO_DEVICES)
        _picofuse_objc_devices_read("${PICO_DEVICES}" _layer_2)
        set(_name_2 "${PICO_DEVICES}")
        set(_layers 3)
    endif()
    math(EXPR _last_layer "${_layers} - 1")

    # The classes they name, each once
    set(_classes)
    foreach(_index RANGE ${_last_layer})
        _picofuse_objc_devices_classes("${_layer_${_index}}" _classes)
    endforeach()
    list(REMOVE_DUPLICATES _classes)

    # The source: each layer as a string, registered from a constructor, before main(),
    # and a function which is kept, though it's never called, which references the
    # classes, so they're linked
    set(_source "// Generated by picofuse_objc_devices() for ${TARGET}\n")
    string(APPEND _source "#include <Devices/Devices.h>\n\n")
    foreach(_index RANGE ${_last_layer})
        set(_layer "${_layer_${_index}}")
        string(REPLACE "\\" "\\\\" _layer "${_layer}")
        string(REPLACE "\"" "\\\"" _layer "${_layer}")
        string(REPLACE "\n" "\\n\"\n    \"" _layer "${_layer}")
        string(APPEND _source "static const char _layer_${_index}[] =\n    \"${_layer}\";\n")
    endforeach()
    string(APPEND _source "\n__attribute__((used)) static void _link_classes(void) {\n")
    foreach(_class IN LISTS _classes)
        string(APPEND _source "  (void)[${_class} class];\n")
    endforeach()
    string(APPEND _source "}\n\n__attribute__((constructor)) static void _register_devices(void) {\n")
    foreach(_index RANGE ${_last_layer})
        set(_name "${_name_${_index}}")
        string(REPLACE "\\" "\\\\" _name "${_name}")
        string(REPLACE "\"" "\\\"" _name "${_name}")
        string(APPEND _source "  NXDeviceManagerRegister(\"${_name}\", _layer_${_index});\n")
    endforeach()
    string(APPEND _source "}\n")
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
    message(STATUS "${TARGET}: devices for PICO_DISPLAY=${_names_text}: ${_classes_text}")
endfunction()
