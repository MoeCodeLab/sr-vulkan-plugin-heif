cmake_minimum_required(VERSION 3.16)
project(sr-vulkan-plugin-heif LANGUAGES C CXX)

include(ExternalProject)

if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

set(SR_HEIF_INSTALL_DIR "${CMAKE_CURRENT_BINARY_DIR}/deps-install")
set(SR_HEIF_STAGE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/sr_vulkan_plugin_heif/_libs" CACHE PATH "Directory to copy runtime shared libraries into")
set(SR_HEIF_LICENSE_STAGE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/sr_vulkan_plugin_heif/licenses" CACHE PATH "Directory to copy LGPL license files into")

if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/third_party/libde265/CMakeLists.txt")
    message(FATAL_ERROR "Missing submodule third_party/libde265. Run: git submodule update --init --recursive")
endif()
if(NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/third_party/libheif/CMakeLists.txt")
    message(FATAL_ERROR "Missing submodule third_party/libheif. Run: git submodule update --init --recursive")
endif()

set(_COMMON_CMAKE_ARGS
    -DCMAKE_BUILD_TYPE=${CMAKE_BUILD_TYPE}
    -DCMAKE_INSTALL_PREFIX=${SR_HEIF_INSTALL_DIR}
    -DCMAKE_INSTALL_BINDIR=bin
    -DCMAKE_INSTALL_LIBDIR=lib
    -DCMAKE_INSTALL_INCLUDEDIR=include
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON
    -DCMAKE_POLICY_DEFAULT_CMP0091:STRING=NEW
    -DCMAKE_MSVC_RUNTIME_LIBRARY:STRING=MultiThreaded$<$<CONFIG:Debug>:Debug>DLL
)

if(CMAKE_C_COMPILER)
    list(APPEND _COMMON_CMAKE_ARGS -DCMAKE_C_COMPILER=${CMAKE_C_COMPILER})
endif()
if(CMAKE_CXX_COMPILER)
    list(APPEND _COMMON_CMAKE_ARGS -DCMAKE_CXX_COMPILER=${CMAKE_CXX_COMPILER})
endif()
if(CMAKE_OSX_ARCHITECTURES)
    list(APPEND _COMMON_CMAKE_ARGS -DCMAKE_OSX_ARCHITECTURES=${CMAKE_OSX_ARCHITECTURES})
endif()
if(CMAKE_OSX_DEPLOYMENT_TARGET)
    list(APPEND _COMMON_CMAKE_ARGS -DCMAKE_OSX_DEPLOYMENT_TARGET=${CMAKE_OSX_DEPLOYMENT_TARGET})
endif()

# Configure relative RPATH so libheif finds libde265 in the same directory without LD_LIBRARY_PATH
if(APPLE)
    set(_RPATH_ARGS
        -DCMAKE_MACOSX_RPATH=ON
        -DCMAKE_INSTALL_RPATH=@loader_path
        -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON
        -DCMAKE_INSTALL_NAME_DIR=@rpath
    )
elseif(UNIX)
    set(_RPATH_ARGS
        -DCMAKE_INSTALL_RPATH=\$ORIGIN
        -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON
    )
else()
    set(_RPATH_ARGS)
endif()

# 1. Build libde265 as a shared library (LGPL-3.0, decoder only)
ExternalProject_Add(deps-libde265
    SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/third_party/libde265"
    BINARY_DIR "${CMAKE_CURRENT_BINARY_DIR}/libde265"
    INSTALL_DIR "${SR_HEIF_INSTALL_DIR}"
    CMAKE_ARGS
        ${_COMMON_CMAKE_ARGS}
        ${_RPATH_ARGS}
        -DBUILD_SHARED_LIBS=ON
        -DENABLE_SDL=OFF
        -DENABLE_DECODER=ON
        -DENABLE_ENCODER=OFF
        -DENABLE_SHERLOCK265=OFF
        -DENABLE_INTERNAL_DEVELOPMENT_TOOLS=OFF
        -DWITH_FUZZERS=OFF
    BUILD_COMMAND ${CMAKE_COMMAND} --build <BINARY_DIR> --config ${CMAKE_BUILD_TYPE}
    INSTALL_COMMAND ${CMAKE_COMMAND} --install <BINARY_DIR> --config ${CMAKE_BUILD_TYPE}
)

if(WIN32)
    set(_LIBDE265_LIB "${SR_HEIF_INSTALL_DIR}/lib/de265.lib")
elseif(APPLE)
    set(_LIBDE265_LIB "${SR_HEIF_INSTALL_DIR}/lib/libde265.dylib")
else()
    set(_LIBDE265_LIB "${SR_HEIF_INSTALL_DIR}/lib/libde265.so")
endif()

# 2. Build libheif as a shared library (LGPL-3.0, libde265 HEVC decoder ONLY; x265/GPL strictly OFF)
ExternalProject_Add(deps-libheif
    DEPENDS deps-libde265
    SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/third_party/libheif"
    BINARY_DIR "${CMAKE_CURRENT_BINARY_DIR}/libheif"
    INSTALL_DIR "${SR_HEIF_INSTALL_DIR}"
    CMAKE_ARGS
        ${_COMMON_CMAKE_ARGS}
        ${_RPATH_ARGS}
        -DCMAKE_PREFIX_PATH=${SR_HEIF_INSTALL_DIR}
        -DBUILD_SHARED_LIBS=ON
        -DENABLE_PLUGIN_LOADING=OFF
        -DWITH_LIBDE265=ON
        -DWITH_LIBDE265_PLUGIN=OFF
        -DLIBDE265_INCLUDE_DIR=${SR_HEIF_INSTALL_DIR}/include
        -DLIBDE265_LIBRARY=${_LIBDE265_LIB}
        -DWITH_X265=OFF
        -DWITH_X264=OFF
        -DWITH_KVAZAAR=OFF
        -DWITH_UVG266=OFF
        -DWITH_VVDEC=OFF
        -DWITH_VVENC=OFF
        -DWITH_OpenH264_DECODER=OFF
        -DWITH_DAV1D=OFF
        -DWITH_AOM_DECODER=OFF
        -DWITH_AOM_ENCODER=OFF
        -DWITH_SvtEnc=OFF
        -DWITH_RAV1E=OFF
        -DWITH_JPEG_DECODER=OFF
        -DWITH_JPEG_ENCODER=OFF
        -DWITH_OpenJPEG_DECODER=OFF
        -DWITH_OpenJPEG_ENCODER=OFF
        -DWITH_OPENJPH_ENCODER=OFF
        -DWITH_FFMPEG_DECODER=OFF
        -DWITH_UNCOMPRESSED_CODEC=OFF
        -DWITH_WEBCODECS=OFF
        -DWITH_EXAMPLES=OFF
        -DWITH_GDK_PIXBUF=OFF
        -DBUILD_TESTING=OFF
    BUILD_COMMAND ${CMAKE_COMMAND} --build <BINARY_DIR> --config ${CMAKE_BUILD_TYPE}
    INSTALL_COMMAND ${CMAKE_COMMAND} --install <BINARY_DIR> --config ${CMAKE_BUILD_TYPE}
)

# 3. Stage runtime shared libraries and LGPL-3.0 notices into the Python package
add_custom_target(stage-heif-plugin ALL
    DEPENDS deps-libheif
    COMMAND ${CMAKE_COMMAND}
        -DSR_HEIF_INSTALL_DIR=${SR_HEIF_INSTALL_DIR}
        -DSR_HEIF_STAGE_DIR=${SR_HEIF_STAGE_DIR}
        -DSR_HEIF_LICENSE_STAGE_DIR=${SR_HEIF_LICENSE_STAGE_DIR}
        -DSR_HEIF_SOURCE_DIR=${CMAKE_CURRENT_SOURCE_DIR}
        -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/stage_libs.cmake"
    COMMENT "Staging libheif & libde265 runtime libraries and LGPL-3.0 notices"
)
