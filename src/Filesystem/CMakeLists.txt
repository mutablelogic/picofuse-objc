set(NAME "picofuse-objc-filesystem")

# Volumes on block devices, and the files and directories on them, in one tree
add_library(${NAME} STATIC
    NXFileInfo.m
    NXVolume.m
    NXFileManager.m
)
target_include_directories(${NAME} PUBLIC ${PROJECT_SOURCE_DIR}/include)
target_include_directories(${NAME} PRIVATE ${PROJECT_SOURCE_DIR}/src/Foundation)
target_link_libraries(${NAME} PUBLIC picofuse-objc-application PkgConfig::PICOFUSE_FS)

# Install alongside picofuse, for the same board or host
picofuse_objc_install(${NAME}
    DESCRIPTION "Objective-C Filesystem framework"
    REQUIRES picofuse-objc-application picofuse-fs
    HEADERS Filesystem
)
