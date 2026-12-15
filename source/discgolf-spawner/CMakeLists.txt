cmake_minimum_required(VERSION 3.24)
project(discgolf_spawner LANGUAGES CXX)

if(NOT WIN32 OR NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "Build this on Windows for x64 (Visual Studio 2022, 'x64 Native Tools' prompt).")
endif()

# VISE SDK headers (vise.h / vise.hpp, MIT) are copied into third_party/vise,
# so no VISE SDK package is needed to build.
add_library(discgolf_spawner MODULE src/discgolf_spawner.cpp)
target_include_directories(discgolf_spawner PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/third_party/vise")
target_compile_features(discgolf_spawner PRIVATE cxx_std_20)
target_compile_definitions(discgolf_spawner PRIVATE WIN32_LEAN_AND_MEAN NOMINMAX)
# /EHa is not needed: the __try blocks only wrap plain C calls, as in vise-menu.
target_compile_options(discgolf_spawner PRIVATE /W4 /permissive- /utf-8 /EHsc)
# Static runtime, so the .asi does not need the VC++ redistributable.
set_property(TARGET discgolf_spawner PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")

set_target_properties(discgolf_spawner PROPERTIES
    PREFIX ""
    OUTPUT_NAME "discgolf-spawner"
    SUFFIX ".asi"
)
