#!/usr/bin/env bash
# Release build of Digisto POS and an x86_64 AppImage with Qt, MantisBase,
# libdigisto-mb, libpq, libuuid, and their non-system dependencies bundled.
# glibc, libstdc++, OpenGL, and X11/xcb stay on the host (AppImage convention).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-${ROOT}/build/release-appimage}"
APPDIR="${APPDIR:-${BUILD_DIR}/AppDir}"
DIST_DIR="${DIST_DIR:-${ROOT}/dist}"
TOOL_DIR="${TOOL_DIR:-${BUILD_DIR}/appimage-tools}"

if [[ -z "${QT_ROOT_DIR:-}" ]]; then
    echo "QT_ROOT_DIR must point at a Qt gcc_64 prefix (the directory that contains bin/qmake)." >&2
    exit 1
fi
if [[ "$(uname -m)" != "x86_64" ]]; then
    echo "This package is built for x86_64 only (host is $(uname -m))." >&2
    exit 1
fi

resolve_soname() {
    local soname="$1"
    local path=""
    path="$(ldconfig -p 2>/dev/null | awk -v n="$soname" '$1 == n { print $NF; exit }')"
    if [[ -z "${path}" ]]; then
        path="$(find /usr/lib /usr/lib64 /lib /lib64 /usr/lib/x86_64-linux-gnu /lib/x86_64-linux-gnu \
            -name "${soname}" -print -quit 2>/dev/null || true)"
    fi
    if [[ -z "${path}" || ! -e "${path}" ]]; then
        echo "Could not locate ${soname}." >&2
        exit 1
    fi
    # Keep the SONAME path (libuuid.so.1). Resolving the symlink deploys the
    # real filename (libuuid.so.1.3.0), which the dynamic loader will not open.
    echo "${path}"
}

link_sonames() {
    local dir="$1"
    local lib soname base
    while IFS= read -r -d '' lib; do
        soname="$(readelf -d "${lib}" 2>/dev/null | awk -F'[][]' '/SONAME/ { print $2; exit }')"
        if [[ -z "${soname}" ]]; then
            continue
        fi
        base="$(dirname "${lib}")"
        if [[ ! -e "${base}/${soname}" ]]; then
            ln -s "$(basename "${lib}")" "${base}/${soname}"
        fi
    done < <(find "${dir}" -type f -print0)
}

require_in_appdir() {
    local name="$1"
    if ! find "${APPDIR}" -name "${name}" -print -quit | grep -q .; then
        echo "AppDir is missing ${name}." >&2
        exit 1
    fi
}

CMAKE_VERSION="$(sed -n 's/^project(digistoapp VERSION \([0-9][0-9.]*\).*/\1/p' "${ROOT}/CMakeLists.txt")"
if [[ -z "${CMAKE_VERSION}" ]]; then
    echo "Could not read the project version from CMakeLists.txt." >&2
    exit 1
fi
# On a tagged CI build, the git tag is the version users should see,
# including prerelease labels: v0.1.0-rc.1 -> 0.1.0-rc.1.
APP_VERSION="${CMAKE_VERSION}"
if [[ -n "${GITHUB_REF_NAME:-}" ]]; then
    tag_version="${GITHUB_REF_NAME#v}"
    if [[ "${tag_version}" =~ ^[0-9]+\.[0-9]+\.[0-9]+([._-][0-9A-Za-z.]+)?$ ]]; then
        APP_VERSION="${tag_version}"
    else
        echo "Git tag '${GITHUB_REF_NAME}' is not a version string. Using ${CMAKE_VERSION}." >&2
    fi
fi
echo "Application version: ${APP_VERSION}"

echo "Configuring Release build in ${BUILD_DIR}"
cmake -S "${ROOT}" -B "${BUILD_DIR}" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_PREFIX_PATH="${QT_ROOT_DIR}" \
    -DDIGISTO_VERSION="${APP_VERSION}"
cmake --build "${BUILD_DIR}"

if ! grep -q 'CMAKE_BUILD_TYPE:STRING=Release' "${BUILD_DIR}/CMakeCache.txt"; then
    echo "CMake cache is not a Release build." >&2
    exit 1
fi

mkdir -p "${TOOL_DIR}" "${DIST_DIR}"
export APPIMAGE_EXTRACT_AND_RUN=1

download_tool() {
    local url="$1"
    local dest="$2"
    if [[ ! -x "${dest}" ]]; then
        curl -fL --retry 3 --retry-delay 2 -o "${dest}" "${url}"
        chmod +x "${dest}"
    fi
}

download_tool \
    "https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage" \
    "${TOOL_DIR}/linuxdeploy-x86_64.AppImage"
download_tool \
    "https://github.com/linuxdeploy/linuxdeploy-plugin-qt/releases/download/continuous/linuxdeploy-plugin-qt-x86_64.AppImage" \
    "${TOOL_DIR}/linuxdeploy-plugin-qt-x86_64.AppImage"
ln -sfn "${TOOL_DIR}/linuxdeploy-plugin-qt-x86_64.AppImage" "${TOOL_DIR}/linuxdeploy-plugin-qt"

VERSION="${APP_VERSION}"

PQ_LIB="$(resolve_soname libpq.so.5)"
UUID_LIB="$(resolve_soname libuuid.so.1)"
SHADERTOOLS_LIB="${QT_ROOT_DIR}/lib/libQt6ShaderTools.so.6"
OPENGL_LIB="${QT_ROOT_DIR}/lib/libQt6OpenGL.so.6"
if [[ ! -e "${SHADERTOOLS_LIB}" ]]; then
    echo "Qt is missing ${SHADERTOOLS_LIB}. Install the qtshadertools module; Qt5Compat GraphicalEffects needs it." >&2
    exit 1
fi
if [[ ! -e "${OPENGL_LIB}" ]]; then
    echo "Qt is missing ${OPENGL_LIB}. The Wayland EGL integration needs it to create a GL context." >&2
    exit 1
fi
BIN="${BUILD_DIR}/digisto-pos"
MB_LIB="${BUILD_DIR}/digisto-mb/libdigisto-mb.so"
MANTIS_LIB="${ROOT}/3rdParty/mantisbase/libs/x86/libmantisbase.so"

for required in "${BIN}" "${MB_LIB}" "${MANTIS_LIB}" "${QT_ROOT_DIR}/bin/qmake"; do
    if [[ ! -e "${required}" ]]; then
        echo "Missing ${required}." >&2
        exit 1
    fi
done

rm -rf "${APPDIR}"
mkdir -p "${APPDIR}"
find "${DIST_DIR}" -maxdepth 1 -name '*.AppImage' -delete

export VERSION
export LINUXDEPLOY_OUTPUT_VERSION="${VERSION}"
# Release builds are already compiled without debug info. The strip binary
# shipped inside linuxdeploy cannot read RELR sections in newer system libraries.
export NO_STRIP=1
export QMAKE="${QT_ROOT_DIR}/bin/qmake"
export PATH="${TOOL_DIR}:${QT_ROOT_DIR}/bin:${PATH}"
export QML_SOURCES_PATHS="${ROOT}/ui:${ROOT}/app"
export EXTRA_PLATFORM_PLUGINS="libqwayland.so;libqoffscreen.so"
export LDAI_OUTPUT="Digisto-POS-${VERSION}-x86_64.AppImage"

(
    cd "${DIST_DIR}"
    "${TOOL_DIR}/linuxdeploy-x86_64.AppImage" \
        --appdir "${APPDIR}" \
        --executable "${BIN}" \
        --library "${MB_LIB}" \
        --library "${MANTIS_LIB}" \
        --library "${PQ_LIB}" \
        --library "${UUID_LIB}" \
        --library "${SHADERTOOLS_LIB}" \
        --library "${OPENGL_LIB}" \
        --desktop-file "${ROOT}/packaging/digisto-pos.desktop" \
        --icon-file "${ROOT}/packaging/digisto-pos.png" \
        --plugin qt
)

link_sonames "${APPDIR}/usr/lib"

# linuxdeploy ships libqwayland.so and the shell/decoration plugins, but not
# the client buffer integration. On Wayland that plugin is what creates the
# OpenGL context; without it Qt Quick aborts ("Failed to initialize graphics
# backend for OpenGL").
install_qt_plugin() {
    local rel="$1"
    local src="${QT_ROOT_DIR}/plugins/${rel}"
    local dest="${APPDIR}/usr/plugins/${rel}"
    if [[ ! -f "${src}" ]]; then
        echo "Qt is missing plugins/${rel}." >&2
        exit 1
    fi
    mkdir -p "$(dirname "${dest}")"
    cp -a "${src}" "${dest}"
}
install_qt_plugin wayland-graphics-integration-client/libqt-plugin-wayland-egl.so
install_qt_plugin xcbglintegrations/libqxcb-glx-integration.so
install_qt_plugin xcbglintegrations/libqxcb-egl-integration.so

for name in \
    digisto-pos \
    libdigisto-mb.so \
    libmantisbase.so \
    libQt6Core.so.6 \
    libQt6Gui.so.6 \
    libQt6Qml.so.6 \
    libQt6Quick.so.6 \
    libQt6Network.so.6 \
    libQt6Widgets.so.6 \
    libQt6PrintSupport.so.6 \
    libQt6ShaderTools.so.6 \
    libQt6OpenGL.so.6 \
    libqt-plugin-wayland-egl.so \
    libqxcb-glx-integration.so \
    libqxcb-egl-integration.so \
    libpq.so.5 \
    libuuid.so.1 \
    libcups.so.2 \
    libqxcb.so \
    libqwayland.so \
    libqopensslbackend.so \
    libcupsprintersupport.so \
    libqjpeg.so \
    libqsvg.so
do
    require_in_appdir "${name}"
done

for pattern in 'libssl.so.*' 'libcrypto.so.*' 'libldap.so.*'; do
    if ! find "${APPDIR}" -name "${pattern}" -print -quit | grep -q .; then
        echo "AppDir is missing ${pattern} (required by libpq)." >&2
        exit 1
    fi
done

for module in \
    QtQuick/qmldir \
    QtQuick/Controls/Basic/qmldir \
    QtQuick/Layouts/qmldir \
    QtQuick/Dialogs/qmldir \
    QtQuick/Effects/qmldir \
    Qt5Compat/GraphicalEffects/qmldir \
    Qt/labs/platform/qmldir \
    Qt/labs/qmlmodels/qmldir
do
    if ! find "${APPDIR}" -path "*/${module}" -print -quit | grep -q .; then
        echo "AppDir is missing QML module ${module}." >&2
        exit 1
    fi
done

(
    cd "${DIST_DIR}"
    "${TOOL_DIR}/linuxdeploy-x86_64.AppImage" \
        --appdir "${APPDIR}" \
        --output appimage
)

APPIMAGE="$(find "${DIST_DIR}" -maxdepth 1 -name '*.AppImage' -print -quit)"
if [[ -z "${APPIMAGE}" ]]; then
    echo "linuxdeploy did not produce an AppImage in ${DIST_DIR}." >&2
    exit 1
fi
FINAL="${DIST_DIR}/Digisto-POS-${VERSION}-x86_64.AppImage"
if [[ "${APPIMAGE}" != "${FINAL}" ]]; then
    mv "${APPIMAGE}" "${FINAL}"
fi
chmod +x "${FINAL}"

echo "AppImage: ${FINAL}"
