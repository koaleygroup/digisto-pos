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

# cmake -B build -DCMAKE_PREFIX_PATH=/path/to/mantisbase-[linux/win/mac]-cpp-dev
set(MantisBase_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../3rdParty/mantisbase/cmake)
find_package(MantisBase REQUIRED)
# PUBLIC so unit/integration tests that include digisto-mb headers also link MantisBase.
target_link_libraries(digisto-mb PUBLIC mantisbase::shared)

include(GNUInstallDirs)
set_target_properties(digisto-mb PROPERTIES
    INSTALL_RPATH "$ORIGIN"
)
install(TARGETS digisto-mb
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
)
get_target_property(_MB_SHARED_LIB mantisbase::shared IMPORTED_LOCATION)
install(FILES "${_MB_SHARED_LIB}" DESTINATION ${CMAKE_INSTALL_LIBDIR})
# Expose for test RPATH / LD_LIBRARY_PATH (imported target is directory-scoped).
get_filename_component(DIGISTO_MANTISBASE_LIB_DIR "${_MB_SHARED_LIB}" DIRECTORY)
set(DIGISTO_MANTISBASE_LIB_DIR "${DIGISTO_MANTISBASE_LIB_DIR}" PARENT_SCOPE)

target_link_libraries(digisto-mb
    PRIVATE
    Qt6::Core
    Qt6::Network
)

target_include_directories(digisto-mb
    PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}
    ${MantisBase_INCLUDE_DIRS}
)
# Public headers (access.h) include mantisbase; consumers need the same opts.
target_compile_definitions(digisto-mb
    PUBLIC
    EXTERNAL_OPTS_OPENVPN
)
