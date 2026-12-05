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
)

target_compile_definitions(digisto-mb PRIVATE NO_OLD_WC_NAMES NO_OLD_MD5_NAME)

# cmake -B build -DCMAKE_PREFIX_PATH=/path/to/mantisbase-[linux/win/mac]-cpp-dev
set(MantisBase_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../3rdParty/mantisbase/cmake)
find_package(MantisBase REQUIRED)
target_link_libraries(digisto-mb PRIVATE mantisbase::shared)

target_link_libraries(digisto-mb
    PRIVATE
    Qt6::Core
    Qt6::Network
)

target_include_directories(digisto-mb
    PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}    
)
