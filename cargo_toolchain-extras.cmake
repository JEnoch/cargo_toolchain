# Make find_best_cargo() available to packages that find_package(cargo_toolchain).
# Most consumers only need the CARGO_COMMAND environment hook and can ignore this.
include("${cargo_toolchain_DIR}/find_best_cargo.cmake")
