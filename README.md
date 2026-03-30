# cargo_toolchain

A ROS 2 package exposing a versioned `cargo` binary from Ubuntu or Debian (e.g. `cargo-1.91`) as a plain
`cargo` command on PATH during colcon builds. Packages that need Rust should declare a
build dependency on this package instead of depending on `cargo` directly.

For other Linux distributions, their `cargo` package is used, as the Rust version is regularly updated for such package.

## How it works

1. At CMake configure time, a glob on `/usr/bin/cargo-[0-9]*` finds the newest
   versioned cargo installed on the system (natural-sort descending, picks first).
2. At install time, a `cargo` symlink pointing to that binary is created in
   `lib/cargo_toolchain/`.
3. An ament environment hook (`env_hooks/cargo_toolchain.dsv.in`) prepends
   `lib/cargo_toolchain/` to `PATH`. colcon sources this hook before building
   any downstream package, so `cargo` resolves to the symlink automatically.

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
