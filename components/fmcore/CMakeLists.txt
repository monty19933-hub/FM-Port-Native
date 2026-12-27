cmake_minimum_required(VERSION 3.20)

project(fmcore VERSION 0.3.0 LANGUAGES CXX)

option(FMCORE_BUILD_TESTS "Build fmcore tests" ON)
option(FMCORE_BUILD_EXAMPLE "Build the original-content demo" ON)
option(FMCORE_BUILD_BRIDGE "Build the JSON bridge used by the Godot shell" ON)
set(FMCORE_RETAIL_TEST_CACHE "" CACHE PATH "Private imported retail cache used for exact native bridge lifecycle tests")
if(FMCORE_RETAIL_TEST_CACHE STREQUAL "" AND DEFINED ENV{FM_RETAIL_CACHE})
    set(FMCORE_RETAIL_TEST_CACHE "$ENV{FM_RETAIL_CACHE}")
endif()

add_library(fmcore STATIC
    src/campaign.cpp
    src/fmcore.cpp
    src/manifest.cpp
    src/retail.cpp
    src/retail_json.cpp
)
add_library(fmcore::fmcore ALIAS fmcore)

target_compile_features(fmcore PUBLIC cxx_std_20)
target_include_directories(fmcore
    PUBLIC
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
        $<INSTALL_INTERFACE:include>
)

if(MSVC)
    target_compile_options(fmcore PRIVATE /W4 /permissive-)
else()
    target_compile_options(fmcore PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion)
endif()

if(FMCORE_BUILD_EXAMPLE)
    add_executable(fmcore_demo examples/demo.cpp)
    target_link_libraries(fmcore_demo PRIVATE fmcore::fmcore)
endif()

if(FMCORE_BUILD_BRIDGE)
    add_executable(fmcore-bridge tools/fmcore_bridge.cpp)
    target_link_libraries(fmcore-bridge PRIVATE fmcore::fmcore)
    if(MINGW)
        target_link_options(fmcore-bridge PRIVATE -municode)
    endif()
endif()

include(CTest)
if(BUILD_TESTING AND FMCORE_BUILD_TESTS)
    add_executable(fmcore_tests tests/fmcore_tests.cpp)
    target_link_libraries(fmcore_tests PRIVATE fmcore::fmcore)
    add_test(NAME fmcore_tests COMMAND fmcore_tests)
    if(FMCORE_BUILD_BRIDGE)
        add_test(NAME fmcore_bridge_smoke COMMAND fmcore-bridge draft-preview 270544960)
        add_test(
            NAME fmcore_bridge_determinism
            COMMAND ${CMAKE_COMMAND}
                -DBRIDGE=$<TARGET_FILE:fmcore-bridge>
                -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/bridge_determinism.cmake
        )
        if(FMCORE_RETAIL_TEST_CACHE AND EXISTS "${FMCORE_RETAIL_TEST_CACHE}/catalog/native_content.json")
            add_executable(fmcore_corridor tests/retail_corridor.cpp)
            target_link_libraries(fmcore_corridor PRIVATE fmcore::fmcore)
            add_test(NAME fmcore_corridor COMMAND fmcore_corridor "${FMCORE_RETAIL_TEST_CACHE}")
            add_executable(fmcore_journey tests/retail_journey.cpp)
            target_link_libraries(fmcore_journey PRIVATE fmcore::fmcore)
            add_test(NAME fmcore_journey COMMAND fmcore_journey "${FMCORE_RETAIL_TEST_CACHE}")
            add_executable(fmcore_special tests/retail_special.cpp)
            target_link_libraries(fmcore_special PRIVATE fmcore::fmcore)
            add_test(NAME fmcore_special COMMAND fmcore_special "${FMCORE_RETAIL_TEST_CACHE}")
            add_executable(fmcore_versus tests/retail_versus.cpp)
            target_link_libraries(fmcore_versus PRIVATE fmcore::fmcore)
            add_test(NAME fmcore_versus COMMAND fmcore_versus "${FMCORE_RETAIL_TEST_CACHE}")
            add_executable(fmcore_spoils tests/retail_spoils.cpp)
            target_link_libraries(fmcore_spoils PRIVATE fmcore::fmcore)
            add_test(NAME fmcore_spoils COMMAND fmcore_spoils "${FMCORE_RETAIL_TEST_CACHE}")
            add_test(
                NAME fmcore_retail_bridge_lifecycle
                COMMAND ${CMAKE_COMMAND}
                    -DBRIDGE=$<TARGET_FILE:fmcore-bridge>
                    -DRETAIL_CACHE=${FMCORE_RETAIL_TEST_CACHE}
                    -DSESSION=${CMAKE_CURRENT_BINARY_DIR}/fmcore-retail-lifecycle.fmsave
                    -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/retail_bridge_lifecycle.cmake
            )
        endif()
    endif()
endif()

include(GNUInstallDirs)
install(TARGETS fmcore EXPORT fmcoreTargets
    ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
if(FMCORE_BUILD_BRIDGE)
    install(TARGETS fmcore-bridge RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
endif()
install(DIRECTORY include/ DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})
install(FILES README.md LICENSE THIRD_PARTY_NOTICES.md
    docs/CAMPAIGN_V1.md docs/RETAIL_BRIDGE_V1.md
    DESTINATION ${CMAKE_INSTALL_DOCDIR}
)
install(EXPORT fmcoreTargets
    NAMESPACE fmcore::
    DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/fmcore
)
