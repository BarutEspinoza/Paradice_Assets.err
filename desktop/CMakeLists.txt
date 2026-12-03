# © 2026 Byleem Codex.
# Pixmotor Studio: app de escritorio (webview/webview + motor pixmotor nativo).
#   cmake -S desktop -B build -DCMAKE_BUILD_TYPE=Release && cmake --build build -j
# Windows: WebView2 (cabeceras por NuGet, las baja la propia librería webview); macOS: WKWebView; Linux: WebKitGTK 4.1.
cmake_minimum_required(VERSION 3.20)
project(pixmotor_studio VERSION 1.0.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "" FORCE)
endif()
option(STUDIO_WERROR "Tratar los avisos como errores" OFF)
set(STUDIO_UI_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../creator/dist" CACHE PATH "Carpeta con la interfaz compilada (creator/dist)")
set(STUDIO_CATALOG_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../catalog" CACHE PATH "Catálogo que se copia junto al ejecutable")

if(APPLE)
  enable_language(OBJCXX)
endif()
if(MSVC)
  # CRT estático: el .zip de Windows no necesita el redistribuible de Visual C++
  set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
endif()

# ---------------------------------------------------------------- motor
set(PIXMOTOR_BUILD_CLI OFF CACHE BOOL "" FORCE)
set(PIXMOTOR_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(PIXMOTOR_THREADS ON CACHE BOOL "" FORCE)
add_subdirectory("${CMAKE_CURRENT_SOURCE_DIR}/../engine" "${CMAKE_CURRENT_BINARY_DIR}/pixmotor" EXCLUDE_FROM_ALL)

# ---------------------------------------------------------------- webview (versión fijada)
include(FetchContent)
set(WEBVIEW_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(WEBVIEW_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(WEBVIEW_BUILD_DOCS OFF CACHE BOOL "" FORCE)
set(WEBVIEW_BUILD_SHARED_LIBRARY OFF CACHE BOOL "" FORCE)
set(WEBVIEW_BUILD_STATIC_LIBRARY ON CACHE BOOL "" FORCE)
set(WEBVIEW_INSTALL_TARGETS OFF CACHE BOOL "" FORCE)
set(WEBVIEW_ENABLE_PACKAGING OFF CACHE BOOL "" FORCE)
set(WEBVIEW_ENABLE_CHECKS OFF CACHE BOOL "" FORCE)
FetchContent_Declare(webview
  GIT_REPOSITORY https://github.com/webview/webview.git
  GIT_TAG 0.12.0
  GIT_SHALLOW TRUE)
FetchContent_MakeAvailable(webview)

# ---------------------------------------------------------------- interfaz incrustada
add_executable(px_embed tools/embed.cpp)
set(UI_FILES index.html styles.css bridge.js pixmotor.js app.js catalog.js export.js studio.js)
set(UI_PATHS "")
foreach(f ${UI_FILES})
  if(NOT EXISTS "${STUDIO_UI_DIR}/${f}")
    message(FATAL_ERROR "Falta ${STUDIO_UI_DIR}/${f}: compila antes la interfaz con creator/build.sh")
  endif()
  list(APPEND UI_PATHS "${STUDIO_UI_DIR}/${f}")
endforeach()
set(ICON_PNG "${CMAKE_CURRENT_SOURCE_DIR}/res/icon.png")
set(UI_DATA_CPP "${CMAKE_CURRENT_BINARY_DIR}/ui_data.cpp")
add_custom_command(OUTPUT "${UI_DATA_CPP}"
  COMMAND px_embed "${UI_DATA_CPP}" ${UI_PATHS} "${ICON_PNG}"
  DEPENDS px_embed ${UI_PATHS} "${ICON_PNG}"
  COMMENT "Incrustando la interfaz (creator/dist)")

# ---------------------------------------------------------------- app
set(STUDIO_SOURCES
  src/main.cpp src/bridge.cpp src/catalog_bundle.cpp src/export_job.cpp src/util.cpp "${UI_DATA_CPP}")
if(WIN32)
  list(APPEND STUDIO_SOURCES src/platform_win.cpp res/app.rc)
elseif(APPLE)
  list(APPEND STUDIO_SOURCES src/platform_mac.mm)
else()
  list(APPEND STUDIO_SOURCES src/platform_linux.cpp)
endif()

if(WIN32)
  add_executable(pixmotor-studio WIN32 ${STUDIO_SOURCES})
  set_target_properties(pixmotor-studio PROPERTIES OUTPUT_NAME "Pixmotor Studio")
  target_link_options(pixmotor-studio PRIVATE /ENTRY:mainCRTStartup)
  target_link_libraries(pixmotor-studio PRIVATE shell32 ole32 shlwapi user32 gdi32)
  target_compile_definitions(pixmotor-studio PRIVATE UNICODE _UNICODE NOMINMAX WIN32_LEAN_AND_MEAN)
elseif(APPLE)
  set(MACOSX_BUNDLE_ICON_FILE icon.icns)
  set(ICNS "${CMAKE_CURRENT_SOURCE_DIR}/res/icon.icns")
  set_source_files_properties("${ICNS}" PROPERTIES MACOSX_PACKAGE_LOCATION Resources)
  add_executable(pixmotor-studio MACOSX_BUNDLE ${STUDIO_SOURCES} "${ICNS}")
  set_target_properties(pixmotor-studio PROPERTIES
    OUTPUT_NAME "Pixmotor Studio"
    MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/res/Info.plist.in"
    MACOSX_BUNDLE_BUNDLE_NAME "Pixmotor Studio"
    MACOSX_BUNDLE_GUI_IDENTIFIER "es.byleem.pixmotor-studio"
    MACOSX_BUNDLE_SHORT_VERSION_STRING "${PROJECT_VERSION}"
    MACOSX_BUNDLE_BUNDLE_VERSION "${PROJECT_VERSION}")
  target_link_libraries(pixmotor-studio PRIVATE "-framework Cocoa" "-framework UniformTypeIdentifiers")
else()
  add_executable(pixmotor-studio ${STUDIO_SOURCES})
  set_target_properties(pixmotor-studio PROPERTIES OUTPUT_NAME "pixmotor-studio")
endif()

target_include_directories(pixmotor-studio PRIVATE src "${CMAKE_CURRENT_SOURCE_DIR}/../engine/src")
target_link_libraries(pixmotor-studio PRIVATE pixmotor webview::core_static)
target_compile_definitions(pixmotor-studio PRIVATE PIXMOTOR_STUDIO_VERSION="${PROJECT_VERSION}" WEBVIEW_HEADER)
if(MSVC)
  target_compile_options(pixmotor-studio PRIVATE /W4 /utf-8 /EHsc)
  target_compile_definitions(pixmotor-studio PRIVATE _CRT_SECURE_NO_WARNINGS)
  if(STUDIO_WERROR)
    target_compile_options(pixmotor-studio PRIVATE /WX)
  endif()
else()
  target_compile_options(pixmotor-studio PRIVATE -Wall -Wextra)
  if(STUDIO_WERROR)
    target_compile_options(pixmotor-studio PRIVATE -Werror)
  endif()
endif()

# El catálogo viaja junto al ejecutable (Windows/Linux: carpeta `catalog`; macOS: Contents/Resources/catalog).
if(APPLE)
  set(CATALOG_DEST "$<TARGET_BUNDLE_CONTENT_DIR:pixmotor-studio>/Resources/catalog")
else()
  set(CATALOG_DEST "$<TARGET_FILE_DIR:pixmotor-studio>/catalog")
endif()
add_custom_command(TARGET pixmotor-studio POST_BUILD
  COMMAND ${CMAKE_COMMAND} -E copy_directory "${STUDIO_CATALOG_DIR}" "${CATALOG_DEST}"
  COMMENT "Copiando el catálogo")
