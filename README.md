# cargo_toolchain

Sets the `CARGO_COMMAND` environment variable to the most recent `cargo` available on the system,
so that ROS packages building Rust code get a modern toolchain without anyone having to `export`
anything by hand.

## Why

On Debian and Ubuntu the `cargo` package installs the Rust version that matches the distribution
release date (1.75 on Ubuntu 24.04) and is never upgraded to a newer Rust. Newer toolchains ship
instead as *side-by-side* packages: `cargo-1.93` installs `/usr/bin/cargo-1.93` and does **not**
provide a `cargo` symlink.

That is a problem for Rust projects whose dependencies regularly raise their MSRV (Minimum
Supported Rust Version).

`CARGO_COMMAND` is the variable both [colcon-cargo] and
[zenoh-c](https://github.com/eclipse-zenoh/zenoh-c/pull/1300) already consult to override the cargo
executable, so pointing it at the right binary is enough to build with a recent Rust.

[colcon-cargo]: https://github.com/colcon/colcon-cargo

## How it works

1. At configure time, `find_best_cargo()` (see `cmake/find_best_cargo.cmake`) scans `PATH` for
   every `cargo` and `cargo-X.Y` executable, runs `--version` on each, and keeps the greatest.
2. The result is published as an ament environment hook — `cargo_command.dsv` for colcon and
   `cargo_command.sh` for plain `source install/setup.bash` — using `set-if-unset`, so a value the
   user exported themselves is never overwritten.
3. colcon sources that hook before building any package that depends on `cargo_toolchain`.

## Usage

Add a build dependency to your `package.xml`:

```xml
<buildtool_depend>cargo_toolchain</buildtool_depend>
```

and build with `--packages-up-to` so that colcon installs `cargo_toolchain` and sources its
environment before compiling your package:

```bash
colcon build --packages-up-to <your_package>
```

A CMake package can also reuse the detection directly:

```cmake
find_package(cargo_toolchain REQUIRED)
find_best_cargo()  # sets CARGO_BIN and CARGO_VERSION
```

## Overrides

Both are honoured ahead of the automatic scan, and neither is overwritten by the hook:

```bash
export CARGO_COMMAND=/usr/bin/cargo-1.91          # environment
colcon build --cmake-args -DCARGO_COMMAND=cargo-1.91   # CMake variable
```

## Required change in `rosdistro/rosdep/base.yaml`

The `cargo-latest` rosdep key resolves to the newest cargo packaged for the platform:

```yaml
cargo-latest:
  arch: [rust]  # version regularly updated - see https://archlinux.org/packages/extra/x86_64/rust
  debian: [cargo]  # 1.85 in trixie, 1.95 in forky/sid - see the Debian note below
  fedora: [cargo]  # version regularly updated - see https://packages.fedoraproject.org/pkgs/rust/cargo/index.html
  gentoo: [dev-lang/rust]  # version regularly updated - see https://packages.gentoo.org/packages/dev-lang/rust
  nixos: [cargo]  # version regularly updated - see https://search.nixos.org/packages?channel=25.11&show=cargo&query=cargo
  openembedded: [cargo@openembedded-core]  # version regularly updated - see https://layers.openembedded.org/layerindex/branch/scarthgap/layer/lts-rust-mixin/
  opensuse: [cargo]  # version regularly updated - see https://software.opensuse.org/package/cargo
  rhel: [cargo]  # version regularly updated - see https://docs.redhat.com/en/documentation/red_hat_developer_tools/1/html/using_rust_1.88.0_toolset/rust-toolset
  ubuntu:
    '*': [cargo]
    noble: [cargo-1.91]     # newest available in 24.04
    questing: [cargo-1.91]
    resolute: [cargo-1.93]  # newest available in 26.04
```

> **Note:** `cargo` older than 1.91 cannot build Rust projects that use git references as
> dependencies (as `rmw_zenoh` does), because of a conflict with `libgit2-1.7.2`.
> See [LP #2139436](https://bugs.launchpad.net/ubuntu/+source/rustc-1.85/+bug/2139436).

### Why Debian stays on plain `cargo`

Debian has no versioned `cargo-X.Y` packages at all. Its two newer toolchains both look tempting
and are both unusable from rosdep:

- **`cargo-web` 1.96** (source `rustc-web`, bullseye/bookworm) declares `Conflicts: cargo`, and both
  packages own `/usr/bin/cargo`. rosdep runs one `apt-get install -y` per package, so the two keys
  never share a transaction and no error is raised; and because `cargo` is a *real* Debian package,
  rosdep's virtual-package fallback never consults `cargo-web`'s `Provides: cargo`. A sibling
  package resolving the plain `cargo` key therefore makes apt silently remove `cargo-web` and drop
  back to Rust 1.63, with exit code 0 — an order-dependent flip-flop.
- **`trixie-backports`' `cargo` 1.94** cannot be expressed either: rosdep never enables an apt
  source, has no `pkg/suite` syntax, and its only `pkg=version` form has the version half stripped
  before the `dpkg-query` check, so a pin would read as already satisfied by any installed `cargo`.

Both remain available as manual opt-ins, which the `set-if-unset` hook respects:

```bash
sudo apt install cargo-web                    # bookworm
sudo apt -t trixie-backports install cargo    # trixie, backports enabled
export CARGO_COMMAND=/path/to/cargo           # anything else
```
