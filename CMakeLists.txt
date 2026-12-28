cmake_minimum_required(VERSION 3.20)

project(FMPort
  VERSION 0.12.64
  DESCRIPTION "Disc-backed native Forbidden Memories reimplementation"
  LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
if(MSVC)
  set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
endif()

include(CTest)
if(BUILD_TESTING)
  add_executable(fm-native-io-tests components/platform/native_io_tests.cpp)
  add_test(NAME fmplatform.native-io COMMAND fm-native-io-tests)
endif()

option(FM_BUILD_IMPORTER "Build the fm-import disc tool" ON)
option(FM_BUILD_CORE "Build the deterministic fmcore library" ON)

if(FM_BUILD_IMPORTER)
  if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/components/fmimport/CMakeLists.txt")
    add_subdirectory(components/fmimport)
  else()
    message(WARNING "components/fmimport is not present yet")
  endif()
endif()

if(FM_BUILD_CORE)
  if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/components/fmcore/CMakeLists.txt")
    add_subdirectory(components/fmcore)
  else()
    message(WARNING "components/fmcore is not present yet")
  endif()
endif()

include(GNUInstallDirs)
install(FILES LICENSE THIRD_PARTY_NOTICES.md README.md
  DESTINATION "${CMAKE_INSTALL_DATADIR}/doc/FMPort")
install(DIRECTORY schemas docs
  DESTINATION "${CMAKE_INSTALL_DATADIR}/doc/FMPort")
