cmake_minimum_required(VERSION 3.15)
project(cargo_toolchain NONE)

find_package(ament_cmake_core REQUIRED)

# Find the newest versioned cargo binary (cargo-X.Y) on the system.
# Uses GLOB so it works regardless of the exact version installed by rosdep.
file(GLOB _cargo_candidates LIST_DIRECTORIES false "/usr/bin/cargo-[0-9]*")
if(_cargo_candidates)
  list(SORT _cargo_candidates COMPARE NATURAL ORDER DESCENDING)
  list(GET _cargo_candidates 0 CARGO_EXECUTABLE)
  message(STATUS "cargo_toolchain: using versioned cargo: ${CARGO_EXECUTABLE}")

  # Install a 'cargo' symlink into lib/cargo_toolchain/.
  # The env hook below adds lib/cargo_toolchain/ to PATH at build time.
  install(CODE "
    file(MAKE_DIRECTORY \"\${CMAKE_INSTALL_PREFIX}/lib/cargo_toolchain\")
    file(CREATE_LINK \"${CARGO_EXECUTABLE}\"
      \"\${CMAKE_INSTALL_PREFIX}/lib/cargo_toolchain/cargo\" SYMBOLIC)
  ")
else()
  # No versioned cargo found: install nothing.
  # The developer's own PATH will determine which cargo is used.
  message(STATUS "cargo_toolchain: no versioned cargo-X.Y found, skipping symlink")
endif()

# Register env hook: adds lib/cargo_toolchain/ to PATH when colcon sources
# this package's install space before building downstream packages.
ament_environment_hooks("env_hooks/cargo_toolchain.dsv.in")

ament_package()
