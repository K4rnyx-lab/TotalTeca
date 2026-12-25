cmake_minimum_required(VERSION 3.20)
project(TotalTecaCore VERSION 1.0.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
# Todo con código independiente de posición: el núcleo también va dentro de totalteca.dll/.so
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# Por defecto se compilan SQLite (con búsqueda FTS5), zlib y zstd dentro del programa,
# para que funcione igual en Windows y Android sin depender de lo que tenga
# instalado cada equipo.
option(TT_SYSTEM_DEPS "Usar SQLite, zlib y zstd del sistema en lugar de los incluidos" OFF)
# Las pantallas (app/) solo necesitan totalteca.dll: sin ttcli ni pruebas.
option(TT_SOLO_BIBLIOTECA "Compilar solo la biblioteca totalteca (para la aplicación)" OFF)

if(TT_SYSTEM_DEPS)
  find_package(SQLite3 REQUIRED)
  find_package(ZLIB REQUIRED)
  set(TT_SQLITE SQLite::SQLite3)
  set(TT_ZLIB ZLIB::ZLIB)
  find_path(ZSTD_INCLUDE_DIR zstd.h REQUIRED)
  find_library(ZSTD_LIBRARY NAMES zstd REQUIRED)
  add_library(tt_zstd INTERFACE)
  target_include_directories(tt_zstd INTERFACE ${ZSTD_INCLUDE_DIR})
  target_link_libraries(tt_zstd INTERFACE ${ZSTD_LIBRARY})
  set(TT_ZSTD tt_zstd)
else()
  include(FetchContent)
  FetchContent_Declare(sqlite_amalgamation
    URL https://www.sqlite.org/2024/sqlite-amalgamation-3470200.zip
    DOWNLOAD_EXTRACT_TIMESTAMP TRUE)
  FetchContent_Declare(zlib_src
    GIT_REPOSITORY https://github.com/madler/zlib.git
    GIT_TAG v1.3.1
    GIT_SHALLOW TRUE)
  set(ZLIB_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
  # zstd: compresión de los catálogos .tteca (más pequeña y rápida que zlib). Solo se descargan
  # sus fuentes y se compilan aquí (sin su CMake, que añadía reglas de instalación que fallaban en Windows).
  FetchContent_Declare(zstd_src
    GIT_REPOSITORY https://github.com/facebook/zstd.git
    GIT_TAG v1.5.6
    GIT_SHALLOW TRUE
    SOURCE_SUBDIR no_usar_su_cmake)
  FetchContent_MakeAvailable(sqlite_amalgamation zlib_src zstd_src)
  file(GLOB TT_ZSTD_FUENTES
    ${zstd_src_SOURCE_DIR}/lib/common/*.c
    ${zstd_src_SOURCE_DIR}/lib/compress/*.c
    ${zstd_src_SOURCE_DIR}/lib/decompress/*.c)
  add_library(tt_zstd STATIC ${TT_ZSTD_FUENTES})
  target_include_directories(tt_zstd PUBLIC $<BUILD_INTERFACE:${zstd_src_SOURCE_DIR}/lib>)
  # Con hilos: comprime con todos los núcleos (guardar mucho más rápido con catálogos grandes).
  find_package(Threads REQUIRED)
  target_compile_definitions(tt_zstd PRIVATE ZSTD_DISABLE_ASM ZSTD_MULTITHREAD)
  target_link_libraries(tt_zstd PRIVATE Threads::Threads)
  set_target_properties(tt_zstd PROPERTIES POSITION_INDEPENDENT_CODE ON)
  set(TT_ZSTD tt_zstd)

  add_library(tt_sqlite STATIC ${sqlite_amalgamation_SOURCE_DIR}/sqlite3.c)
  target_include_directories(tt_sqlite PUBLIC ${sqlite_amalgamation_SOURCE_DIR})
  target_compile_definitions(tt_sqlite PUBLIC
    SQLITE_ENABLE_FTS5 SQLITE_ENABLE_DBSTAT_VTAB SQLITE_THREADSAFE=1 SQLITE_DQS=0)
  if(UNIX)
    find_package(Threads REQUIRED)
    target_link_libraries(tt_sqlite PUBLIC Threads::Threads ${CMAKE_DL_LIBS} m)
  endif()

  # zlibstatic no publica sus carpetas de cabeceras (zconf.h se genera al compilar).
  target_include_directories(zlibstatic PUBLIC ${zlib_src_SOURCE_DIR} ${zlib_src_BINARY_DIR})
  set(TT_SQLITE tt_sqlite)
  set(TT_ZLIB zlibstatic)
endif()

# Lectura del índice de los .7z (huellas de las ROM sin descomprimir): LZMA SDK de 7-Zip (dominio público), incluido
# en third_party/lzma-sdk (versión 24.09, solo lo que hace falta para leer archivos .7z).
file(GLOB TT_LZMA_FUENTES CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/third_party/lzma-sdk/*.c)
add_library(tt_lzma STATIC ${TT_LZMA_FUENTES})
target_include_directories(tt_lzma PUBLIC $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/third_party/lzma-sdk>)
target_compile_definitions(tt_lzma PRIVATE Z7_ST)
set_target_properties(tt_lzma PROPERTIES POSITION_INDEPENDENT_CODE ON)

file(GLOB TT_CORE_SOURCES CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/src/*.cpp)
list(REMOVE_ITEM TT_CORE_SOURCES ${CMAKE_CURRENT_SOURCE_DIR}/src/capi.cpp)
add_library(totalteca_core STATIC ${TT_CORE_SOURCES})
target_include_directories(totalteca_core PUBLIC include)
target_link_libraries(totalteca_core PUBLIC ${TT_SQLITE} ${TT_ZLIB} ${TT_ZSTD} PRIVATE tt_lzma)
if(WIN32)
  # Expulsar y quitar con seguridad (optical.cpp).
  target_link_libraries(totalteca_core PUBLIC setupapi cfgmgr32)
endif()

# Biblioteca para las pantallas (Flutter, dart:ffi): totalteca.dll / libtotalteca.so
add_library(totalteca SHARED src/capi.cpp)
target_link_libraries(totalteca PRIVATE totalteca_core)
target_include_directories(totalteca PUBLIC include)
set_target_properties(totalteca PROPERTIES CXX_VISIBILITY_PRESET hidden)

if(MSVC)
  foreach(t totalteca_core totalteca)
    target_compile_options(${t} PRIVATE /utf-8 /W3)
  endforeach()
endif()

if(TT_SOLO_BIBLIOTECA)
  return()
endif()

add_executable(ttcli tools/ttcli.cpp)
target_link_libraries(ttcli PRIVATE totalteca_core)

enable_testing()
add_executable(tt_tests tests/tests.cpp)
target_link_libraries(tt_tests PRIVATE totalteca_core)
add_test(NAME nucleo COMMAND tt_tests)

# Pruebas adicionales: cada tests/test_*.cpp es un programa de pruebas propio.
file(GLOB TT_EXTRA_TESTS CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/tests/test_*.cpp)
foreach(src ${TT_EXTRA_TESTS})
  get_filename_component(name ${src} NAME_WE)
  add_executable(${name} ${src})
  if(name MATCHES "^test_capi" OR name STREQUAL "test_etiquetas")
    target_link_libraries(${name} PRIVATE totalteca)
  else()
    target_link_libraries(${name} PRIVATE totalteca_core)
  endif()
  add_test(NAME ${name} COMMAND ${name})
  target_compile_definitions(${name} PRIVATE TT_FUENTES="${CMAKE_CURRENT_SOURCE_DIR}/src")
  if(MSVC)
    target_compile_options(${name} PRIVATE /utf-8 /W3)
  endif()
endforeach()

if(MSVC)
  foreach(t ttcli tt_tests)
    target_compile_options(${t} PRIVATE /utf-8 /W3)
  endforeach()
endif()
