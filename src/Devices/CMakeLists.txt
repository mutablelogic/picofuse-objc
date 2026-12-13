set(NAME "picofuse-objc-devices")

# A class for each device, each a file of its own, so a program only links those it
# uses, and their drivers
add_library(${NAME} STATIC
    NXDeviceManager.m
    SDLWindow.m
    DRMDisplay.m
    PimoroniDisplayPack.m
    PimoroniInkyPack.m
    PimoroniPresto.m
    WaveshareEPaper75HD.m
    WaveshareEPaper97.m
    LinuxInput.m
    BME280Sensor.m
    BME680Sensor.m
    LSM6DS3Sensor.m
    LTR559Sensor.m
    QwSTPad.m
    SDLAudio.m
    PimoroniAudioPack.m
)
target_include_directories(${NAME} PUBLIC ${PROJECT_SOURCE_DIR}/include)
target_include_directories(${NAME} PRIVATE ${PROJECT_SOURCE_DIR}/src/Foundation)
target_link_libraries(${NAME} PUBLIC picofuse-objc-graphics picofuse-objc-audio
                      picofuse-objc-application PkgConfig::PICOFUSE_DEV)

# Install alongside picofuse, for the same board or host
picofuse_objc_install(${NAME}
    DESCRIPTION "Objective-C Devices framework"
    REQUIRES picofuse-objc-graphics picofuse-objc-audio picofuse-objc-application picofuse-dev
    HEADERS Devices
)
