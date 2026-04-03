cmake_minimum_required(VERSION 3.15)
project(cargo_toolchain NONE)

find_package(ament_cmake_core REQUIRED)

# Install the cargo wrapper script as 'cargo' in bin/.
# The ament workspace setup adds <prefix>/bin to PATH, so downstream packages
# will find this wrapper when they invoke 'cargo'.
# The selection strategy is controlled at runtime via CARGO_SELECTION_STRATEGY.
install(PROGRAMS scripts/cargo.sh DESTINATION bin RENAME cargo)

ament_package()
