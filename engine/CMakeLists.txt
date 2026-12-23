# © 2026 Byleem Codex.
cmake_minimum_required(VERSION 3.20)
project(pixmotor VERSION 1.0.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_C_STANDARD 11)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "" FORCE)
endif()

get_directory_property(PM_IS_SUBPROJECT PARENT_DIRECTORY)
if(PM_IS_SUBPROJECT)
  set(PM_DEFAULT_EXTRAS OFF)
else()
  set(PM_DEFAULT_EXTRAS ON)
endif()

option(PIXMOTOR_BUILD_CLI "Compilar pixmotor-cli" ${PM_DEFAULT_EXTRAS})
option(PIXMOTOR_BUILD_TESTS "Compilar las pruebas (ctest)" ${PM_DEFAULT_EXTRAS})
option(PIXMOTOR_WERROR "Tratar los avisos como errores" OFF)
option(PIXMOTOR_BUILD_WASM_SMOKE "Compilar la prueba mínima wasm_smoke (Emscripten/Android/otros)" OFF)
option(PIXMOTOR_SHARED "Compilar la librería como compartida (.so/.dll)" OFF)
option(PIXMOTOR_NUMPY_FMA "Emular el orden de sumas/FMA de OpenBLAS (paridad bit a bit con numpy)" OFF)
if(EMSCRIPTEN)
  set(PM_THREADS_DEFAULT OFF)
else()
  set(PM_THREADS_DEFAULT ON)
endif()
option(PIXMOTOR_THREADS "Permitir render paralelo de sheets con std::thread" ${PM_THREADS_DEFAULT})

# ---------------------------------------------------------------- librería
set(PM_SOURCES
  src/mathx.cpp src/json.cpp src/palette.cpp src/archetypes.cpp src/persona.cpp src/persona_moves.cpp src/asset.cpp src/primitives.cpp
  src/renderer.cpp src/pixelart.cpp src/expr.cpp src/recipe.cpp src/animators.cpp src/effects.cpp src/catalog.cpp src/escala.cpp src/pack.cpp src/blocks.cpp src/anim.cpp src/session.cpp src/options.cpp src/export.cpp src/png.cpp src/tile_core.cpp src/tile_pixel.cpp src/tile_gens.cpp src/tile_gens2.cpp src/tile_entries.cpp src/tile_util.cpp src/tile_auto.cpp src/tile_wall.cpp src/tile_map.cpp src/tile_recipe.cpp src/tile_biome.cpp src/tile_layers.cpp src/tile_scatter.cpp src/capi.cpp
  src/fauna_abejas.cpp
  src/audio/dsp.cpp src/audio/synth.cpp src/audio/io.cpp
  src/fauna_granja.cpp
  src/fauna_corral.cpp
  src/fauna_peces.cpp)

if(PIXMOTOR_SHARED)
  add_library(pixmotor SHARED ${PM_SOURCES})
  target_compile_definitions(pixmotor PUBLIC PIXMOTOR_SHARED PRIVATE PIXMOTOR_BUILDING)
  if(NOT MSVC)
    set_target_properties(pixmotor PROPERTIES CXX_VISIBILITY_PRESET hidden VISIBILITY_INLINES_HIDDEN ON)
  endif()
else()
  add_library(pixmotor STATIC ${PM_SOURCES})
endif()
target_include_directories(pixmotor PUBLIC $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>)
target_include_directories(pixmotor PRIVATE src)
target_include_directories(pixmotor SYSTEM PRIVATE third_party/stb)

if(PIXMOTOR_NUMPY_FMA)
  target_compile_definitions(pixmotor PUBLIC PM_NUMPY_FMA=1)
endif()
if(PIXMOTOR_THREADS)
  find_package(Threads REQUIRED)
  target_compile_definitions(pixmotor PUBLIC PIXMOTOR_THREADS)
  target_link_libraries(pixmotor PUBLIC Threads::Threads)
endif()

# La librería usa excepciones internamente (nunca cruzan el API C); Emscripten las desactiva por defecto.
if(EMSCRIPTEN)
  target_compile_options(pixmotor PUBLIC -fexceptions)
  target_link_options(pixmotor PUBLIC -fexceptions)
endif()

# Determinismo: sin -ffast-math y sin contracción FMA automática.
if(MSVC)
  target_compile_options(pixmotor PUBLIC /fp:precise /utf-8)
  target_compile_options(pixmotor PRIVATE /W4)
  target_compile_definitions(pixmotor PRIVATE _CRT_SECURE_NO_WARNINGS)
  if(PIXMOTOR_WERROR)
    target_compile_options(pixmotor PRIVATE /WX)
  endif()
else()
  target_compile_options(pixmotor PUBLIC -ffp-contract=off)
  target_compile_options(pixmotor PRIVATE -Wall -Wextra)
  if(PIXMOTOR_WERROR)
    target_compile_options(pixmotor PRIVATE -Werror)
  endif()
endif()

# ---------------------------------------------------------------- CLI
if(PIXMOTOR_BUILD_CLI)
  add_executable(pixmotor-cli cli/main.cpp cli/audio_cli.cpp)
  target_link_libraries(pixmotor-cli PRIVATE pixmotor)
  target_include_directories(pixmotor-cli PRIVATE src)
  if(MSVC)
    target_compile_options(pixmotor-cli PRIVATE /W4)
    target_compile_definitions(pixmotor-cli PRIVATE _CRT_SECURE_NO_WARNINGS)
    if(PIXMOTOR_WERROR)
      target_compile_options(pixmotor-cli PRIVATE /WX)
    endif()
  else()
    target_compile_options(pixmotor-cli PRIVATE -Wall -Wextra)
    if(PIXMOTOR_WERROR)
      target_compile_options(pixmotor-cli PRIVATE -Werror)
    endif()
  endif()
endif()

# Hojas de enjambres (abejas, abejorros, avispas)
if(PIXMOTOR_BUILD_CLI)
  add_executable(pixmotor-abejas cli/abejas_cli.cpp)
  target_link_libraries(pixmotor-abejas PRIVATE pixmotor)
  target_include_directories(pixmotor-abejas PRIVATE src)
endif()

# ---------------------------------------------------------------- prueba mínima (WASM, Android, etc.)
if(PIXMOTOR_BUILD_WASM_SMOKE)
  add_executable(wasm_smoke tests/wasm_smoke.c)
  target_link_libraries(wasm_smoke PRIVATE pixmotor)
  set_target_properties(wasm_smoke PROPERTIES LINKER_LANGUAGE CXX)
  if(EMSCRIPTEN)
    target_link_options(wasm_smoke PRIVATE -sEXIT_RUNTIME=1 -sALLOW_MEMORY_GROWTH=1)
  endif()
endif()

# ---------------------------------------------------------------- pruebas
if(PIXMOTOR_BUILD_TESTS)
  enable_testing()
  add_subdirectory(tests)
endif()

# Instalación (cabecera C + librería)
include(GNUInstallDirs)
install(TARGETS pixmotor ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR} LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
        RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES include/pixmotor.h DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})
if(PIXMOTOR_BUILD_CLI)
  install(TARGETS pixmotor-cli RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
endif()
