# Copyright 2026 ZettaScale Technology
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

include_guard(GLOBAL)

# Query `<bin> --version` and return the parsed version, or "" when the binary
# is missing, not executable, or does not behave like cargo.
function(_cargo_toolchain_query_version bin out_var)
  execute_process(
    COMMAND "${bin}" --version
    RESULT_VARIABLE _res
    OUTPUT_VARIABLE _out
    ERROR_QUIET
    OUTPUT_STRIP_TRAILING_WHITESPACE
  )
  if(NOT _res EQUAL 0)
    set(${out_var} "" PARENT_SCOPE)
    return()
  endif()
  if(NOT _out MATCHES "^cargo ([0-9]+\\.[0-9]+(\\.[0-9]+)?)")
    set(${out_var} "" PARENT_SCOPE)
    return()
  endif()
  set(${out_var} "${CMAKE_MATCH_1}" PARENT_SCOPE)
endfunction()

#
# Locate the most recent cargo binary available on the system.
#
# On Debian and Ubuntu the `cargo` package is pinned to the Rust version that
# shipped with the distribution release, while newer toolchains are installed
# side-by-side under a versioned name (`cargo-1.93` -> /usr/bin/cargo-1.93,
# with no `cargo` symlink). This scans PATH for both spellings and keeps the
# one reporting the greatest version.
#
# Resolution order:
#   1. the CARGO_COMMAND CMake variable, if set (-DCARGO_COMMAND=<path or name>)
#   2. the CARGO_COMMAND environment variable, if set
#   3. the greatest `cargo --version` found in PATH
#
# Sets in the caller scope:
#   CARGO_BIN      absolute path of the selected binary
#   CARGO_VERSION  its version, e.g. "1.93.1"
#
function(find_best_cargo)
  # An explicit request always wins over the automatic scan.
  set(_explicit "")
  if(CARGO_COMMAND)
    set(_explicit "${CARGO_COMMAND}")
    set(_origin "the CARGO_COMMAND CMake variable")
  elseif(NOT "$ENV{CARGO_COMMAND}" STREQUAL "")
    set(_explicit "$ENV{CARGO_COMMAND}")
    set(_origin "the CARGO_COMMAND environment variable")
  endif()

  if(_explicit)
    set(_bin "${_explicit}")
    if(NOT IS_ABSOLUTE "${_bin}")
      unset(_cargo_toolchain_explicit CACHE)
      find_program(_cargo_toolchain_explicit NAMES "${_explicit}")
      set(_bin "${_cargo_toolchain_explicit}")
      unset(_cargo_toolchain_explicit CACHE)
    endif()
    if(NOT _bin OR NOT EXISTS "${_bin}")
      message(FATAL_ERROR "cargo_toolchain: ${_origin} is set to '${_explicit}' "
        "but no such executable could be found")
    endif()
    _cargo_toolchain_query_version("${_bin}" _ver)
    if(NOT _ver)
      message(FATAL_ERROR "cargo_toolchain: '${_bin}' (from ${_origin}) does not "
        "behave like cargo: '--version' failed or was not understood")
    endif()
    message(STATUS "cargo_toolchain: using ${_bin} (${_ver}) from ${_origin}")
    set(CARGO_BIN "${_bin}" PARENT_SCOPE)
    set(CARGO_VERSION "${_ver}" PARENT_SCOPE)
    return()
  endif()

  # Scan PATH for `cargo` and `cargo-X.Y`, keeping the greatest version.
  # TO_CMAKE_PATH turns the native PATH (':'- or ';'-separated) into a list.
  file(TO_CMAKE_PATH "$ENV{PATH}" _path_dirs)
  set(_seen "")
  set(_best_bin "")
  set(_best_ver "")
  foreach(_dir IN LISTS _path_dirs)
    if(NOT IS_DIRECTORY "${_dir}")
      continue()
    endif()
    file(GLOB _candidates "${_dir}/cargo" "${_dir}/cargo-[0-9]*")
    foreach(_cand IN LISTS _candidates)
      if(IS_DIRECTORY "${_cand}")
        continue()
      endif()
      # Several PATH entries often point at the same binary; probe it once.
      get_filename_component(_real "${_cand}" REALPATH)
      list(FIND _seen "${_real}" _idx)
      if(NOT _idx EQUAL -1)
        continue()
      endif()
      list(APPEND _seen "${_real}")

      _cargo_toolchain_query_version("${_cand}" _ver)
      if(_ver AND (NOT _best_ver OR _ver VERSION_GREATER _best_ver))
        set(_best_bin "${_cand}")
        set(_best_ver "${_ver}")
      endif()
    endforeach()
  endforeach()

  if(NOT _best_bin)
    message(FATAL_ERROR "cargo_toolchain: no cargo executable found in PATH. "
      "Install the 'cargo-latest' rosdep key (rosdep install --from-paths src "
      "--ignore-src) or point CARGO_COMMAND at a cargo binary.")
  endif()

  get_filename_component(_best_bin "${_best_bin}" ABSOLUTE)
  message(STATUS "cargo_toolchain: using ${_best_bin} (${_best_ver}), the greatest version in PATH")
  set(CARGO_BIN "${_best_bin}" PARENT_SCOPE)
  set(CARGO_VERSION "${_best_ver}" PARENT_SCOPE)
endfunction()
