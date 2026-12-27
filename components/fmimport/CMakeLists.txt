cmake_minimum_required(VERSION 3.20)

project(fmimport VERSION 0.5.0 LANGUAGES CXX)

add_library(fmimport STATIC
    src/importer.cpp
    src/movie.cpp
    src/music.cpp
)
add_library(fmimport::fmimport ALIAS fmimport)
target_compile_features(fmimport PUBLIC cxx_std_20)
target_include_directories(fmimport
    PUBLIC
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
        $<INSTALL_INTERFACE:include>
)

if(MSVC)
    target_compile_options(fmimport PRIVATE /W4 /permissive-)
else()
    target_compile_options(fmimport PRIVATE -Wall -Wextra -Wpedantic)
endif()

add_executable(fm-import src/main.cpp)
target_compile_features(fm-import PRIVATE cxx_std_20)
target_link_libraries(fm-import PRIVATE fmimport::fmimport)
target_compile_definitions(fm-import PRIVATE FMIMPORT_VERSION="${PROJECT_VERSION}")
if(MINGW)
    target_link_options(fm-import PRIVATE -municode)
endif()

include(GNUInstallDirs)
install(TARGETS fmimport fm-import
    EXPORT fmimport-targets
    ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
install(DIRECTORY include/ DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})
install(FILES README.md THIRD_PARTY_NOTICES.md docs/FORMAT_NOTES.md
    docs/NATIVE_CONTENT_CONTRACT.md docs/NATIVE_CONTENT_VERIFICATION.md
    docs/RETAIL_UI_CACHE_CONTRACT.md docs/RETAIL_UI_CACHE_VERIFICATION.md
    docs/RETAIL_UI_V2_CONTRACT.md
    ../../schemas/native-content.schema.json ../../schemas/retail-ui-cache.schema.json
    ../../schemas/retail-ui-cache-v2.schema.json
    ../../schemas/retail-screen-layout.schema.json
    DESTINATION ${CMAKE_INSTALL_DOCDIR}
)
install(EXPORT fmimport-targets
    FILE fmimport-targets.cmake
    NAMESPACE fmimport::
    DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/fmimport
)

include(CTest)
if(BUILD_TESTING)
    add_executable(fmimport-unit-tests tests/unit_tests.cpp)
    target_compile_features(fmimport-unit-tests PRIVATE cxx_std_20)
    target_link_libraries(fmimport-unit-tests PRIVATE fmimport::fmimport)
    add_test(NAME fmimport.unit COMMAND fmimport-unit-tests)

    set(FM_IMPORT_INTEGRATION_CUE "" CACHE FILEPATH
        "Optional path to the supported USA CUE for the private integration test")
    if(FM_IMPORT_INTEGRATION_CUE)
        add_executable(fmimport-integration-test tests/integration_test.cpp)
        target_compile_features(fmimport-integration-test PRIVATE cxx_std_20)
        target_link_libraries(fmimport-integration-test PRIVATE fmimport::fmimport)
        add_test(NAME fmimport.supported-disc
            COMMAND fmimport-integration-test "${FM_IMPORT_INTEGRATION_CUE}")
        set_tests_properties(fmimport.supported-disc PROPERTIES TIMEOUT 600)
    endif()
endif()
