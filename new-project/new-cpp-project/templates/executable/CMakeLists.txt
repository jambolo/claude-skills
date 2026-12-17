# @PROJECT_NAME@ Project

cmake_minimum_required(VERSION 3.28...4.5)
project(@PROJECT_NAME@
    VERSION 0.0.1
    LANGUAGES CXX
)

include(CMakeDependentOption)

#########################################################################
# Options                                                               #
#########################################################################

option(BUILD_SHARED_LIBS "Build libraries as shared libraries" OFF)

cmake_dependent_option(${PROJECT_NAME}_BUILD_TESTS
    "Build ${PROJECT_NAME} tests" OFF "PROJECT_IS_TOP_LEVEL" OFF)

if(PROJECT_IS_TOP_LEVEL)
    if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
        set(CMAKE_BUILD_TYPE "Release" CACHE STRING "Choose the type of build." FORCE)
        set_property(CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS "Debug" "Release" "MinSizeRel" "RelWithDebInfo")
    endif()

    # Keep executables and DLLs together so they run from the build tree on Windows
    set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/bin)
endif()

#########################################################################
# Dependencies                                                          #
#########################################################################

include(FetchContent)

if(${PROJECT_NAME}_BUILD_TESTS)
    set(gtest_force_shared_crt ON CACHE BOOL "" FORCE)
    set(INSTALL_GTEST OFF CACHE BOOL "" FORCE)
    FetchContent_Declare(
        GoogleTest
        GIT_REPOSITORY https://github.com/google/googletest.git
        GIT_TAG        v1.18.0
        GIT_SHALLOW    TRUE
        EXCLUDE_FROM_ALL
        SYSTEM
        FIND_PACKAGE_ARGS NAMES GTest
    )
    # Third-party code is not held to this project's warnings-as-errors
    block()
        set(CMAKE_COMPILE_WARNING_AS_ERROR OFF)
        FetchContent_MakeAvailable(GoogleTest)
    endblock()
endif()

# FetchContent_Declare(
#     CLI11
#     GIT_REPOSITORY https://github.com/CLIUtils/CLI11.git
#     GIT_TAG        v2.7.2
#     GIT_SHALLOW    TRUE
#     EXCLUDE_FROM_ALL
#     SYSTEM
#     FIND_PACKAGE_ARGS
# )
# FetchContent_MakeAvailable(CLI11)

# FetchContent_Declare(
#     nlohmann_json
#     GIT_REPOSITORY https://github.com/nlohmann/json.git
#     GIT_TAG        v3.12.0
#     GIT_SHALLOW    TRUE
#     EXCLUDE_FROM_ALL
#     SYSTEM
#     FIND_PACKAGE_ARGS
# )
# FetchContent_MakeAvailable(nlohmann_json)

# find_package(Misc REQUIRED)
# if(WIN32)
#     find_package(Wx REQUIRED)
# endif()

#########################################################################
# Libraries                                                             #
#########################################################################


#########################################################################
# Executables                                                           #
#########################################################################

add_executable(@EXECUTABLE_NAME@)

target_sources(@EXECUTABLE_NAME@
    PRIVATE
        main.cpp
)

target_include_directories(@EXECUTABLE_NAME@
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}
)

target_link_libraries(@EXECUTABLE_NAME@
    PRIVATE
#        CLI11::CLI11
#        nlohmann_json::nlohmann_json
#        Misc::Misc
#        $<$<TARGET_EXISTS:Wx::Wx>:Wx::Wx>
)

target_compile_features(@EXECUTABLE_NAME@ PRIVATE cxx_std_17)

target_compile_options(@EXECUTABLE_NAME@
    PRIVATE
        $<$<CXX_COMPILER_ID:MSVC>:/W4 /permissive->
        $<$<NOT:$<CXX_COMPILER_ID:MSVC>>:-Wall -Wextra -Wpedantic>
)

target_compile_definitions(@EXECUTABLE_NAME@
    PRIVATE
        $<$<PLATFORM_ID:Windows>:NOMINMAX WIN32_LEAN_AND_MEAN UNICODE _UNICODE>
)

set_target_properties(@EXECUTABLE_NAME@ PROPERTIES CXX_EXTENSIONS OFF)

#########################################################################
# Testing                                                               #
#########################################################################

if(${PROJECT_NAME}_BUILD_TESTS)
    enable_testing()
    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/test/CMakeLists.txt")
        add_subdirectory(test)
    else()
        message(STATUS "${PROJECT_NAME}: no test directory found")
    endif()
endif()
