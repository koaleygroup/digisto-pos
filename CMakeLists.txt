cmake_minimum_required(VERSION 3.16)

project(digistoapp VERSION 0.26.1 LANGUAGES CXX)
# Full string shown in the app. Numeric PROJECT_VERSION cannot hold a
# prerelease label. CI passes the git tag, for example 0.26.0-rc.1.
set(DIGISTO_VERSION "${PROJECT_VERSION}" CACHE STRING
    "Application version string, including a prerelease label when CI builds a tag")
if(DIGISTO_VERSION STREQUAL "")
    set(DIGISTO_VERSION "${PROJECT_VERSION}")
endif()
set(DIGISTO_VERSION_MAJOR "${PROJECT_VERSION_MAJOR}")
set(DIGISTO_VERSION_MINOR "${PROJECT_VERSION_MINOR}")
set(DIGISTO_VERSION_PATCH "${PROJECT_VERSION_PATCH}")
if(DIGISTO_VERSION MATCHES "^([0-9]+)\\.([0-9]+)\\.([0-9]+)")
    set(DIGISTO_VERSION_MAJOR "${CMAKE_MATCH_1}")
    set(DIGISTO_VERSION_MINOR "${CMAKE_MATCH_2}")
    set(DIGISTO_VERSION_PATCH "${CMAKE_MATCH_3}")
endif()
set(CMAKE_CXX_STANDARD 20)

set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(
    Qt6 6.4
    REQUIRED COMPONENTS
        Core
        Quick
        Widgets
        Network
        PrintSupport
)

option(DIGISTO_BUILD_TESTS "Build Digisto unit, integration, and QML tests" ON)
if(DIGISTO_BUILD_TESTS)
    find_package(Qt6 6.4 REQUIRED COMPONENTS Test QuickTest)
    enable_testing()
endif()

qt_standard_project_setup()

include(GNUInstallDirs)

set(CMAKE_AUTORCC ON)

set(SOURCES
    src/main.cpp
    resources.qrc
    src/globals.h
    src/dscontroller.cpp src/dscontroller.h
    src/appupdater.cpp src/appupdater.h
    src/requests.cpp src/requests.h
    src/qaesencryption.h src/qaesencryption.cpp

    src/permissionmanager.h src/permissionmanager.cpp
    src/singleinstanceguard.h src/singleinstanceguard.cpp
    src/receiptprinter.h src/receiptprinter.cpp
    src/stockworkbook.h src/stockworkbook.cpp
)

if (WIN32)
    set(APP_ICON_RESOURCE_FILES icon.rc)
    list(APPEND SOURCES ${APP_ICON_RESOURCE_FILES})
endif()

set(QXLSX_HEADERPATH ${CMAKE_CURRENT_SOURCE_DIR}/3rdParty/QXlsx/header)
set(QXLSX_SOURCEPATH ${CMAKE_CURRENT_SOURCE_DIR}/3rdParty/QXlsx/source)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
add_subdirectory(3rdParty/QXlsx)

qt_add_executable(digisto-pos ${SOURCES}
    src/config.hpp.in)

# Qt for iOS sets MACOSX_BUNDLE_GUI_IDENTIFIER automatically since Qt 6.1.
# If you are developing for iOS or macOS you should consider setting an
# explicit, fixed bundle identifier manually though.
set_target_properties(digisto-pos PROPERTIES
    MACOSX_BUNDLE_GUI_IDENTIFIER app.digisto-pos
    MACOSX_BUNDLE_BUNDLE_VERSION ${PROJECT_VERSION}
    MACOSX_BUNDLE_SHORT_VERSION_STRING ${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
    INSTALL_RPATH "$ORIGIN/../${CMAKE_INSTALL_LIBDIR}"
)

# wolfSSL legacy compat macros (Md5, Sha, ...) collide with
# QCryptographicHash::Md5 / ::Sha512. Disable them for all our TUs.
target_compile_definitions(digisto-pos PRIVATE NO_OLD_WC_NAMES NO_OLD_MD5_NAME)

target_link_libraries(digisto-pos
    PRIVATE
    Qt6::Core
    Qt6::Quick
    Qt6::Widgets
    Qt6::Network
    Qt6::PrintSupport
    QXlsx::QXlsx
)

# Backend shared library (owns MantisBase linkage)
add_subdirectory(digisto-mb)
target_link_libraries(digisto-pos PRIVATE digisto-mb)

if(DIGISTO_BUILD_TESTS)
    add_subdirectory(tests)
endif()

install(TARGETS digisto-pos
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

configure_file(
    ${CMAKE_CURRENT_SOURCE_DIR}/src/config.hpp.in
    ${CMAKE_CURRENT_SOURCE_DIR}/src/config.hpp
)
