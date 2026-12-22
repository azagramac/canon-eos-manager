cmake_minimum_required(VERSION 3.16)
project(camera_bridge VERSION 1.0.0 LANGUAGES C CXX)

set(CMAKE_C_STANDARD 11)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# No hardcoded CPU flags (-march/-mcpu) so builds stay portable across x86_64 and aarch64/arm64.
find_package(PkgConfig REQUIRED)
pkg_check_modules(GPHOTO2 REQUIRED libgphoto2)
pkg_check_modules(GPHOTO2_PORT REQUIRED libgphoto2_port)

add_library(camera_bridge SHARED
    src/camera_bridge.cpp
)

target_include_directories(camera_bridge
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/include
    PRIVATE
        ${GPHOTO2_INCLUDE_DIRS}
        ${GPHOTO2_PORT_INCLUDE_DIRS}
)

target_link_directories(camera_bridge PRIVATE
    ${GPHOTO2_LIBRARY_DIRS}
    ${GPHOTO2_PORT_LIBRARY_DIRS}
)

target_link_libraries(camera_bridge PRIVATE
    ${GPHOTO2_LIBRARIES}
    ${GPHOTO2_PORT_LIBRARIES}
    pthread
)

target_compile_options(camera_bridge PRIVATE
    -Wall
    -Wextra
    -Wpedantic
    -O2
)

set_target_properties(camera_bridge PROPERTIES
    OUTPUT_NAME "camera_bridge"
    VERSION ${PROJECT_VERSION}
    SOVERSION 1
    C_VISIBILITY_PRESET hidden
    CXX_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN ON
    INSTALL_RPATH "$ORIGIN"
)

install(TARGETS camera_bridge
    LIBRARY DESTINATION lib
)
install(FILES include/camera_bridge.h
    DESTINATION include
)
