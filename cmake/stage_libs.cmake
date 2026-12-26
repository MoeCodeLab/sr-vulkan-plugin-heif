file(MAKE_DIRECTORY "${SR_HEIF_STAGE_DIR}")
file(MAKE_DIRECTORY "${SR_HEIF_LICENSE_STAGE_DIR}")

# Clean previous staged libraries to prevent stale artifacts
file(GLOB _OLD_LIBS "${SR_HEIF_STAGE_DIR}/*")
if(_OLD_LIBS)
    file(REMOVE ${_OLD_LIBS})
endif()

if(WIN32)
    file(GLOB _RUNTIME_LIBS
        "${SR_HEIF_INSTALL_DIR}/bin/*heif*.dll"
        "${SR_HEIF_INSTALL_DIR}/bin/*de265*.dll"
        "${SR_HEIF_INSTALL_DIR}/lib/*heif*.dll"
        "${SR_HEIF_INSTALL_DIR}/lib/*de265*.dll"
    )
elseif(APPLE)
    file(GLOB _RUNTIME_LIBS
        "${SR_HEIF_INSTALL_DIR}/lib/libheif*.dylib"
        "${SR_HEIF_INSTALL_DIR}/lib/libde265*.dylib"
    )
else()
    file(GLOB _RUNTIME_LIBS
        "${SR_HEIF_INSTALL_DIR}/lib/libheif.so*"
        "${SR_HEIF_INSTALL_DIR}/lib/libde265.so*"
    )
endif()

if(NOT _RUNTIME_LIBS)
    message(FATAL_ERROR "No libheif/libde265 runtime shared libraries found under ${SR_HEIF_INSTALL_DIR}")
endif()

foreach(_LIB IN LISTS _RUNTIME_LIBS)
    get_filename_component(_NAME "${_LIB}" NAME)
    # On Unix, resolve symlink targets into real files for portable wheels,
    # keeping SONAME entries (e.g. libheif.so.1 / libde265.so.0 / libheif.1.dylib).
    if(IS_SYMLINK "${_LIB}")
        get_filename_component(_REAL "${_LIB}" REALPATH)
        # Skip unversioned dev symlinks if a versioned SONAME is also present, keep primary loader names
        if(APPLE)
            if(_NAME MATCHES "^lib(heif|de265)(\\.[0-9]+)?\\.dylib$")
                file(COPY_FILE "${_REAL}" "${SR_HEIF_STAGE_DIR}/${_NAME}")
            endif()
        elseif(UNIX)
            if(_NAME MATCHES "^lib(heif|de265)\\.so(\\.[0-9]+)?$")
                file(COPY_FILE "${_REAL}" "${SR_HEIF_STAGE_DIR}/${_NAME}")
            endif()
        else()
            file(COPY_FILE "${_REAL}" "${SR_HEIF_STAGE_DIR}/${_NAME}")
        endif()
    else()
        if(WIN32)
            file(COPY_FILE "${_LIB}" "${SR_HEIF_STAGE_DIR}/${_NAME}")
        elseif(APPLE)
            if(_NAME MATCHES "^lib(heif|de265)(\\.[0-9]+)?\\.dylib$")
                file(COPY_FILE "${_LIB}" "${SR_HEIF_STAGE_DIR}/${_NAME}")
            endif()
        else()
            if(_NAME MATCHES "^lib(heif|de265)\\.so(\\.[0-9]+)?$")
                file(COPY_FILE "${_LIB}" "${SR_HEIF_STAGE_DIR}/${_NAME}")
            endif()
        endif()
    endif()
endforeach()

# On macOS, ensure libheif references @loader_path/libde265... via install_name_tool if available
if(APPLE)
    find_program(_INSTALL_NAME_TOOL install_name_tool)
    find_program(_OTOOL otool)
    if(_INSTALL_NAME_TOOL AND _OTOOL)
        file(GLOB _MAC_DYLIBS "${SR_HEIF_STAGE_DIR}/*.dylib")
        foreach(_DYLIB IN LISTS _MAC_DYLIBS)
            get_filename_component(_DNAME "${_DYLIB}" NAME)
            execute_process(COMMAND "${_INSTALL_NAME_TOOL}" -id "@loader_path/${_DNAME}" "${_DYLIB}" RESULT_VARIABLE _RES ERROR_QUIET)
            execute_process(COMMAND "${_OTOOL}" -L "${_DYLIB}" OUTPUT_VARIABLE _DEPS ERROR_QUIET)
            string(REGEX MATCHALL "[^\t\r\n ]*libde265[^\t\r\n ]*\\.dylib" _DE265_REFS "${_DEPS}")
            foreach(_REF IN LISTS _DE265_REFS)
                get_filename_component(_REF_NAME "${_REF}" NAME)
                if(EXISTS "${SR_HEIF_STAGE_DIR}/${_REF_NAME}")
                    execute_process(COMMAND "${_INSTALL_NAME_TOOL}" -change "${_REF}" "@loader_path/${_REF_NAME}" "${_DYLIB}" ERROR_QUIET)
                endif()
            endforeach()
        endforeach()
    endif()
endif()

# Stage LGPL-3.0 license text & attribution notice inside the wheel
if(EXISTS "${SR_HEIF_SOURCE_DIR}/third_party/libheif/COPYING")
    file(COPY_FILE "${SR_HEIF_SOURCE_DIR}/third_party/libheif/COPYING" "${SR_HEIF_LICENSE_STAGE_DIR}/LGPL-3.0.txt")
    file(COPY_FILE "${SR_HEIF_SOURCE_DIR}/third_party/libheif/COPYING" "${SR_HEIF_SOURCE_DIR}/THIRD_PARTY_LICENSES/LGPL-3.0.txt")
endif()
if(EXISTS "${SR_HEIF_SOURCE_DIR}/THIRD_PARTY_LICENSES/NOTICE.md")
    file(COPY_FILE "${SR_HEIF_SOURCE_DIR}/THIRD_PARTY_LICENSES/NOTICE.md" "${SR_HEIF_LICENSE_STAGE_DIR}/NOTICE.md")
endif()
