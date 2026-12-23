cmake_minimum_required(VERSION 3.21)
project(StablecoinPositionPlugin LANGUAGES CXX)

if(DEFINED ENV{LOGOS_MODULE_BUILDER_ROOT})
    include($ENV{LOGOS_MODULE_BUILDER_ROOT}/cmake/LogosModule.cmake)
else()
    message(FATAL_ERROR "LogosModule.cmake not found. Set LOGOS_MODULE_BUILDER_ROOT.")
endif()

file(READ "${CMAKE_CURRENT_SOURCE_DIR}/metadata.json" METADATA_JSON)
string(JSON MODULE_NAME GET ${METADATA_JSON} name)

logos_module(
    NAME ${MODULE_NAME}
    REP_FILE src/stablecoin_position.rep
    SOURCES
        src/fixed_point.h
        src/fixed_point.cpp
        src/module_adapter.h
        src/module_adapter.cpp
        src/screen_model.h
        src/screen_model.cpp
        src/stablecoin_position_backend.h
        src/stablecoin_position_backend.cpp
    INCLUDE_DIRS
        src
)
