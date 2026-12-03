# bricks' display, which is all that's linked, as PICO_DISPLAY names it, with
# picofuse's names: presto, picodisplay114, picodisplay280 or inkypack on a board, and
# waveshare750-mono, waveshare970-gray4, waveshare970-mono, sdl or drm on a host.
# Without one, it's a Presto on its own board, a Pico Display Pack on any other, and
# on a host both a window and the whole screen, which --display chooses between.
# Read by CMakeLists.txt here, and by the build's tests, which build every example,
# and which compile it with EXAMPLE_DEFINITIONS: a PICO_DISPLAY_<NAME> for each, in
# capitals with underscores for hyphens.
if(PICO_BOARD)
    set(_bricks_displays presto picodisplay114 picodisplay280 inkypack)
else()
    set(_bricks_displays waveshare750-mono waveshare970-gray4 waveshare970-mono sdl drm)
endif()
set(PICO_DISPLAY "" CACHE STRING "The display attached, which bricks uses")
if(PICO_DISPLAY STREQUAL "")
    if(PICO_BOARD STREQUAL "pimoroni_presto")
        set(_bricks_display presto)
    elseif(PICO_BOARD)
        set(_bricks_display picodisplay114)
    else()
        set(_bricks_display sdl drm)
    endif()
elseif(PICO_DISPLAY IN_LIST _bricks_displays)
    set(_bricks_display ${PICO_DISPLAY})
else()
    list(JOIN _bricks_displays ", " _bricks_displays)
    message(FATAL_ERROR "bricks: PICO_DISPLAY is ${PICO_DISPLAY}, not one of ${_bricks_displays}")
endif()
set(EXAMPLE_DEFINITIONS)
foreach(_display IN LISTS _bricks_display)
    string(TOUPPER "${_display}" _display)
    string(REPLACE "-" "_" _display "${_display}")
    list(APPEND EXAMPLE_DEFINITIONS PICO_DISPLAY_${_display}=1)
endforeach()
