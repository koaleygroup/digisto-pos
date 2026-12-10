# Digisto test targets (Qt Test + CTest).
# Unit/access helpers, commerce HTTP integration, and QML smoke (#32/#34).

set(DIGISTO_MB_LIB_DIR "${CMAKE_BINARY_DIR}/digisto-mb")
if(NOT DIGISTO_MANTISBASE_LIB_DIR)
    message(FATAL_ERROR "DIGISTO_MANTISBASE_LIB_DIR was not set by digisto-mb")
endif()

function(digisto_configure_test_target target_name)
    target_compile_definitions(${target_name} PRIVATE NO_OLD_WC_NAMES NO_OLD_MD5_NAME)
    set_target_properties(${target_name} PROPERTIES
        BUILD_RPATH "${DIGISTO_MB_LIB_DIR};${DIGISTO_MANTISBASE_LIB_DIR}"
        INSTALL_RPATH "${DIGISTO_MB_LIB_DIR};${DIGISTO_MANTISBASE_LIB_DIR}"
    )
    set(_env
        "LD_LIBRARY_PATH=${DIGISTO_MB_LIB_DIR}:${DIGISTO_MANTISBASE_LIB_DIR}:$ENV{LD_LIBRARY_PATH}"
        "QT_QPA_PLATFORM=offscreen"
    )
    set_tests_properties(${target_name} PROPERTIES ENVIRONMENT "${_env}")
endfunction()

# --- Unit: access helpers ----------------------------------------------------
add_executable(test_access unit/test_access.cpp)
target_link_libraries(test_access
    PRIVATE
    digisto-mb
    Qt6::Core
    Qt6::Test
)
add_test(NAME test_access COMMAND test_access)
digisto_configure_test_target(test_access)

# --- Integration: selling / sales / stock consistency ------------------------
add_executable(test_commerce_flow integration/test_commerce_flow.cpp)
target_link_libraries(test_commerce_flow
    PRIVATE
    digisto-mb
    Qt6::Core
    Qt6::Network
    Qt6::Test
)
add_test(NAME test_commerce_flow COMMAND test_commerce_flow)
digisto_configure_test_target(test_commerce_flow)
set_tests_properties(test_commerce_flow PROPERTIES TIMEOUT 120)

# --- UI / QML smoke (#34) ----------------------------------------------------
add_executable(test_qml
    qml/main.cpp
    qml/tst_utils.qml
    qml/tst_theme.qml
)
target_link_libraries(test_qml
    PRIVATE
    Qt6::Core
    Qt6::Quick
    Qt6::QuickTest
    Qt6::Test
)
target_compile_definitions(test_qml
    PRIVATE
    QUICK_TEST_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}/qml"
    DIGISTO_QML_MODULE_DIR="${CMAKE_SOURCE_DIR}"
)
add_test(NAME test_qml COMMAND test_qml -input "${CMAKE_CURRENT_SOURCE_DIR}/qml")
digisto_configure_test_target(test_qml)
set_tests_properties(test_qml PROPERTIES TIMEOUT 60)
