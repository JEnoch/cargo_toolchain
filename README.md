# cargo_toolchain

Installs a `cargo` wrapper script in `bin/` that selects and delegates to the best
available `cargo` binary on the system. Packages that need Rust should declare a build
dependency on this package instead of depending on `cargo` directly.

The selection strategy is controlled at runtime via the `CARGO_SELECTION_STRATEGY`
environment variable.

## How it works

1. The `scripts/cargo.sh` wrapper is installed as `bin/cargo` in the package prefix.
2. The ament workspace setup adds `<prefix>/bin` to `PATH`, so `cargo` resolves to this
   wrapper automatically when building downstream packages.
3. At invocation time, the wrapper scans `PATH` for all `cargo` and `cargo-X.Y`
   binaries, selects one according to `CARGO_SELECTION_STRATEGY`, and `exec`s it with
   the original arguments.

## Selection strategies

| `CARGO_SELECTION_STRATEGY` | Behavior |
| --- | --- |
| `GREATEST_VERSION` *(default)* | Pick the binary reporting the highest `cargo --version`. |
| `FIRST_IN_PATH` | Pick the first `cargo` or `cargo-X.Y` found in `PATH` order. |
| `FIXED_PATH:<path>` | Use the binary at `<path>` directly. |
| `FIXED_VERSION:<version>` | Use the binary whose version matches exactly; error if not found. |
| `RUSTUP` | Use the cargo managed by `rustup which cargo`; error if rustup is absent. |

Example — pin to a specific version:

```bash
export CARGO_SELECTION_STRATEGY=FIXED_VERSION:1.91.0
colcon build --packages-up-to rmw_zenoh_cpp
```

## Why a versioned cargo?

On Debian and Ubuntu, the `cargo` package installs a version of Rust corresponding to the
distribution release date (e.g. 1.75 on Ubuntu 24.04). This package is never upgraded with
newer Rust versions. Instead, newer versions are shipped as separate `cargo-X.Y` packages
installed side-by-side.

This is problematic for Rust projects whose dependencies regularly raise their MSRV
(Minimum Supported Rust Version) as the Rust toolchain evolves.


## Required change in `rosdistro/rosdep/base.yaml`

The rosdep key `cargo-latest` must map to `cargo-1.91` (or newer) on Ubuntu and Debian.
In `rosdistro/rosdep/base.yaml`, add this entry:

```yaml
cargo-latest:
  arch: [rust]  # version regularly updated - see https://archlinux.org/packages/extra/x86_64/rust
  debian: [cargo-1.91]
  fedora: [cargo]  # version regularly updated - see https://packages.fedoraproject.org/pkgs/rust/cargo/index.html
  gentoo: [dev-lang/rust]  # version regularly updated - see https://packages.gentoo.org/packages/dev-lang/rust
  nixos: [cargo]  # version regularly updated - see https://search.nixos.org/packages?channel=25.11&show=cargo&query=cargo
  openembedded: [cargo@openembedded-core]  # version regularly updated - see https://layers.openembedded.org/layerindex/branch/scarthgap/layer/lts-rust-mixin/
  opensuse: [cargo]  # version regularly updated - see https://software.opensuse.org/package/cargo
  rhel: [cargo]  # version regularly updated - see https://docs.redhat.com/en/documentation/red_hat_developer_tools/1/html/using_rust_1.88.0_toolset/rust-toolset
  ubuntu: [cargo-1.91]
```

> **Note:** packages older than `cargo-1.91` cannot build Rust projects that use git
> references as dependencies (as is the case for `rmw_zenoh`), due to a conflict with
> `libgit2-1.7.2`. See [LP: #2139436](https://bugs.launchpad.net/ubuntu/+source/rustc-1.85/+bug/2139436).


## Usage by ROS packages using Rust

Add a build dependency in your `package.xml`:

```xml
<buildtool_depend>cargo_toolchain</buildtool_depend>
```

Then build with `--packages-up-to` so that colcon installs `cargo_toolchain` and sources
its environment before compiling your package:

```bash
colcon build --packages-up-to <your_package>
```
