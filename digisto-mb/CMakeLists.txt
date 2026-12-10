add_library(digisto-mb SHARED
    mantisbasehost.h
    mantisbasehost.cpp
    routes.h
    routes.cpp
    schema.h
    schema.cpp
    access.h
    access.cpp
    commerce.h
    commerce.cpp
    stockimport.h
    stockimport.cpp
)

target_compile_definitions(digisto-mb PRIVATE NO_OLD_WC_NAMES NO_OLD_MD5_NAME)

# Default to the in-tree Linux package. Windows/macOS CI passes
# -DMantisBase_DIR=<platform-cpp-dev>/cmake for the matching headers + libs.
if(NOT MantisBase_DIR)
    set(MantisBase_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../3rdParty/mantisbase/cmake")
endif()
find_package(MantisBase REQUIRED)
target_link_libraries(digisto-mb PRIVATE mantisbase::shared)

include(GNUInstallDirs)
set_target_properties(digisto-mb PROPERTIES
    INSTALL_RPATH "$ORIGIN"
)
install(TARGETS digisto-mb
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
)
get_target_property(_MB_SHARED_LIB mantisbase::shared IMPORTED_LOCATION)
if(WIN32)
    install(FILES "${_MB_SHARED_LIB}" DESTINATION ${CMAKE_INSTALL_BINDIR})
else()
    install(FILES "${_MB_SHARED_LIB}" DESTINATION ${CMAKE_INSTALL_LIBDIR})
endif()


target_link_libraries(digisto-mb
    PRIVATE
    Qt6::Core
    Qt6::Network
)

target_include_directories(digisto-mb
    PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}    
)
