set(NAME "picofuse-objc-audio")

# What every output shares, and playing: the outputs themselves are in Devices
add_library(${NAME} STATIC
    NXAudioOutput.m
    NXAudioPlayer.m
    NXAudioVoice.m
)
target_include_directories(${NAME} PUBLIC ${PROJECT_SOURCE_DIR}/include)
target_include_directories(${NAME} PRIVATE ${PROJECT_SOURCE_DIR}/src/Foundation)
target_link_libraries(${NAME} PUBLIC picofuse-objc-application PkgConfig::PICOFUSE_SND)

# Install alongside picofuse, for the same board or host
picofuse_objc_install(${NAME}
    DESCRIPTION "Objective-C Audio framework"
    REQUIRES picofuse-objc-application picofuse-snd
    HEADERS Audio
)
