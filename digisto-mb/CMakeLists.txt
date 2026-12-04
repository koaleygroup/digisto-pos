add_library(digisto-mb SHARED
    mantisbasehost.h
    mantisbasehost.cpp
    routes.h
    routes.cpp
)

target_compile_definitions(digisto-mb PRIVATE NO_OLD_WC_NAMES NO_OLD_MD5_NAME)

target_link_libraries(digisto-mb
    PRIVATE
    Qt6::Core
    Qt6::Network
    mantisbase::shared
)

target_include_directories(digisto-mb
    PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}
)
