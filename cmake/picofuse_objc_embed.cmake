# picofuse_objc_embed(<target> <file>)
#
# Builds a file into <target>, such as an MP3, as a C array in a header in the build
# directory, named after the file: clip.mp3 is clip_mp3.h, with
#
#   static const unsigned char _clip_mp3[] = {...};
#   static const unsigned int _clip_mp3_len = ...;
#
# A relative file is in the calling directory. It's made again when the file changes.
# Included by picofuse_objc.cmake.
function(picofuse_objc_embed TARGET FILE)
    get_filename_component(_file "${FILE}" ABSOLUTE BASE_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
    get_filename_component(_name "${_file}" NAME)
    string(MAKE_C_IDENTIFIER "${_name}" _id)
    set(_dir "${CMAKE_CURRENT_BINARY_DIR}/${TARGET}_embed")
    set(_header "${_dir}/${_id}.h")
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${_file}")
    file(READ "${_file}" _hex HEX)
    string(REGEX REPLACE "([0-9a-f][0-9a-f])" "0x\\1," _hex "${_hex}")
    file(SIZE "${_file}" _size)
    file(WRITE "${_header}.tmp"
        "static const unsigned char _${_id}[] = {${_hex}};\n"
        "static const unsigned int _${_id}_len = ${_size};\n")
    configure_file("${_header}.tmp" "${_header}" COPYONLY)
    target_include_directories(${TARGET} PRIVATE "${_dir}")
endfunction()
