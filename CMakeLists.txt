cmake_minimum_required(VERSION 3.16.3)
project(sr-vulkan-plugin-heif VERSION 1.0.0 LANGUAGES C CXX)

include(ExternalProject)

if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

set(SR_HEIF_INSTALL_DIR "${CMAKE_CURRENT_BINARY_DIR}/deps-install")
option(SR_HEIF_NATIVE "Stage an independent native runtime instead of a Python package" OFF)
if(SR_HEIF_NATIVE OR ANDROID OR IOS)
    set(SR_HEIF_STAGE_DIR "${CMAKE_CURRENT_BINARY_DIR}/stage/lib")
    set(SR_HEIF_LICENSE_STAGE_DIR "${CMAKE_CURRENT_BINARY_DIR}/stage/licenses")
else()
    set(SR_HEIF_STAGE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/sr_vulkan_plugin_heif/_libs" CACHE PATH "Wheel libraries")
    set(SR_HEIF_LICENSE_STAGE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/sr_vulkan_plugin_heif/licenses" CACHE PATH "Wheel notices")
endif()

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

# ExternalProject creates independent CMake caches. Forward the actual target
# and compiler, especially when the build host and target are different.
set(_forward CMAKE_MAKE_PROGRAM CMAKE_OSX_SYSROOT CMAKE_OSX_DEPLOYMENT_TARGET)
if(CMAKE_TOOLCHAIN_FILE)
    list(APPEND _forward CMAKE_TOOLCHAIN_FILE)
else()
    list(APPEND _forward CMAKE_C_COMPILER CMAKE_CXX_COMPILER
         CMAKE_C_COMPILER_TARGET CMAKE_CXX_COMPILER_TARGET CMAKE_SYSROOT)
    if(CMAKE_CROSSCOMPILING OR APPLE)
        list(APPEND _forward CMAKE_SYSTEM_NAME CMAKE_SYSTEM_PROCESSOR)
    endif()
endif()
if(ANDROID)
    list(APPEND _forward ANDROID_ABI ANDROID_PLATFORM ANDROID_STL ANDROID_NDK
        CMAKE_ANDROID_ARCH_ABI CMAKE_ANDROID_NDK CMAKE_ANDROID_STL_TYPE CMAKE_SYSTEM_VERSION)
    list(APPEND _COMMON_CMAKE_ARGS -DCMAKE_SHARED_LINKER_FLAGS=-Wl,-z,max-page-size=16384
        -DANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES=ON -DCMAKE_PLATFORM_NO_VERSIONED_SONAME=ON)
elseif(IOS)
    list(APPEND _COMMON_CMAKE_ARGS -DBUILD_FRAMEWORK=ON -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED=NO)
endif()
foreach(key IN LISTS _forward)
    if(DEFINED ${key} AND NOT "${${key}}" STREQUAL "")
        list(APPEND _COMMON_CMAKE_ARGS "-D${key}=${${key}}")
    endif()
endforeach()
if(CMAKE_OSX_ARCHITECTURES)
    string(REPLACE ";" "|" _archs "${CMAKE_OSX_ARCHITECTURES}")
    list(APPEND _COMMON_CMAKE_ARGS "-DCMAKE_OSX_ARCHITECTURES=${_archs}")
endif()

# Configure relative RPATH so libheif finds libde265 in the same directory without LD_LIBRARY_PATH
if(IOS)
    set(_RPATH_ARGS -DCMAKE_MACOSX_RPATH=ON -DCMAKE_INSTALL_NAME_DIR=@rpath
        -DCMAKE_INSTALL_RPATH=@loader_path/.. -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON)
elseif(APPLE)
    set(_RPATH_ARGS
        -DCMAKE_MACOSX_RPATH=ON
        -DCMAKE_INSTALL_RPATH=@loader_path
        -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON
        -DCMAKE_INSTALL_NAME_DIR=@rpath
    )
elseif(UNIX AND NOT ANDROID)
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
    LIST_SEPARATOR "|"
    CMAKE_ARGS
        ${_COMMON_CMAKE_ARGS}
        ${_RPATH_ARGS}
        -DBUILD_SHARED_LIBS=ON
        -DENABLE_SDL=OFF
        # ENABLE_DECODER builds the dec265 command-line tool. The library always decodes.
        -DENABLE_DECODER=OFF
        -DENABLE_ENCODER=OFF
        -DENABLE_SHERLOCK265=OFF
        -DENABLE_INTERNAL_DEVELOPMENT_TOOLS=OFF
        -DWITH_FUZZERS=OFF
    BUILD_COMMAND ${CMAKE_COMMAND} --build <BINARY_DIR> --config ${CMAKE_BUILD_TYPE}
    INSTALL_COMMAND ${CMAKE_COMMAND} --install <BINARY_DIR> --config ${CMAKE_BUILD_TYPE}
)

if(WIN32)
    set(_LIBDE265_LIB "${SR_HEIF_INSTALL_DIR}/lib/de265.lib")
elseif(IOS)
    set(_LIBDE265_LIB "${SR_HEIF_INSTALL_DIR}/Library/Frameworks/de265.framework/de265")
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
    LIST_SEPARATOR "|"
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
        -DWITH_LIBSHARPYUV=OFF
        -DWITH_HEADER_COMPRESSION=OFF
        -DWITH_EXAMPLES=OFF
        -DWITH_GDK_PIXBUF=OFF
        -DBUILD_TESTING=OFF
    BUILD_COMMAND ${CMAKE_COMMAND} --build <BINARY_DIR> --config ${CMAKE_BUILD_TYPE}
    INSTALL_COMMAND ${CMAKE_COMMAND} --install <BINARY_DIR> --config ${CMAKE_BUILD_TYPE}
)

# 3. Stage only the selected platform. Script mode would otherwise use the host OS.
add_custom_target(stage-heif-plugin ALL
    DEPENDS deps-libheif
    COMMAND ${CMAKE_COMMAND}
        -DSR_HEIF_READELF=${CMAKE_READELF}
        -DSR_HEIF_TARGET=${CMAKE_SYSTEM_NAME}
        -DSR_HEIF_VERSION=${PROJECT_VERSION}
        -DSR_HEIF_INSTALL_DIR=${SR_HEIF_INSTALL_DIR}
        -DSR_HEIF_STAGE_DIR=${SR_HEIF_STAGE_DIR}
        -DSR_HEIF_LICENSE_STAGE_DIR=${SR_HEIF_LICENSE_STAGE_DIR}
        -DSR_HEIF_SOURCE_DIR=${CMAKE_CURRENT_SOURCE_DIR}
        -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/stage_libs.cmake"
    VERBATIM
    COMMENT "Staging libheif & libde265 runtime libraries and LGPL-3.0 notices"
)
