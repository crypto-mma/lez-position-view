# Unit tests for the parts that need no Basecamp. Run with `nix build .#unit-tests`.
cmake_minimum_required(VERSION 3.21)
project(StablecoinPositionTests LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 REQUIRED COMPONENTS Core Test)
find_package(Boost REQUIRED)
enable_testing()

add_executable(screen_model_test
    screen_model_test.cpp
    ../../src/fixed_point.cpp
    ../../src/screen_model.cpp
)
target_include_directories(screen_model_test PRIVATE ../../src)
target_link_libraries(screen_model_test PRIVATE Qt6::Core Qt6::Test Boost::headers)
add_test(NAME screen_model COMMAND screen_model_test)
