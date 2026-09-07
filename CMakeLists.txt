cmake_minimum_required(VERSION 3.15)
project(cargo_toolchain NONE)

find_package(ament_cmake_core REQUIRED)

# Select the cargo binary once, at configure time.
include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/find_best_cargo.cmake")
find_best_cargo()

# Publish the selection as CARGO_COMMAND for every downstream package.
# `set-if-unset` so that an explicit `export CARGO_COMMAND=...` keeps winning.
# Defining the descriptor makes ament generate cargo_command.dsv alongside the
# shell hook, which is what colcon actually consumes when building dependents.
set(AMENT_CMAKE_ENVIRONMENT_HOOKS_DESC_cargo_command
  "set-if-unset;CARGO_COMMAND;${CARGO_BIN}")
ament_environment_hooks("${CMAKE_CURRENT_SOURCE_DIR}/env_hook/cargo_command.sh.in")

# Let packages reuse the detection directly, via find_package(cargo_toolchain).
install(
  FILES cmake/find_best_cargo.cmake
  DESTINATION "share/${PROJECT_NAME}/cmake"
)

ament_package(CONFIG_EXTRAS "cargo_toolchain-extras.cmake")
