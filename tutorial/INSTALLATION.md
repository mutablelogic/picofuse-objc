# Running the examples on a Mac or Linux

The latest release for Linux or Macintosh systems can be downloaded from the [releases page](https://github.com/mutablelogic/picofuse-objc/releases). It's a `.tar.gz` archive containing the compiled binaries and necessary headers, in a `picofuse` folder. Unpack it in `/opt`, which makes `/opt/picofuse`, with `linux-amd64` or `linux-arm64` in place of `darwin-arm64` on Linux:

```bash
curl -fLO https://github.com/mutablelogic/picofuse-objc/releases/download/v0.0.7/picofuse-darwin-arm64-v0.0.7.tar.gz
sudo tar -xzf picofuse-darwin-arm64-v0.0.7.tar.gz -C /opt
sudo chown -R "$(id -u):$(id -g)" /opt/picofuse
```

On a Mac, if you downloaded it with a browser, macOS marks what's unpacked as quarantined, and won't run `picotool` or load the libraries it uses, as they're not signed by a registered developer. Remove the mark:

```bash
xattr -dr com.apple.quarantine /opt/picofuse
```

The same goes for anything else downloaded with a browser, such as OpenOCD below. `curl` doesn't add the mark.

You'll also need to install some dependencies, such as development tools and libraries for building and running the framework.

### Linux Dependencies

To build for the host, with GCC's Objective-C compiler, OpenSSL, SDL3 for windows, and libsystemd for Wi-Fi. On Debian trixie, Ubuntu 26.04 or Raspberry Pi OS:

```bash
sudo apt install build-essential cmake pkgconf gobjc libssl-dev libsdl3-dev libsystemd-dev
```

On Fedora:

```bash
sudo dnf install gcc gcc-objc make cmake pkgconf-pkg-config openssl-devel SDL3-devel systemd-devel
```

To build for Pico boards as well, add the Arm GNU toolchain, which links. On Debian, Ubuntu or Raspberry Pi OS:

```bash
sudo apt install gcc-arm-none-eabi libnewlib-arm-none-eabi libstdc++-arm-none-eabi-newlib
```

On Fedora:

```bash
sudo dnf install arm-none-eabi-gcc-cs arm-none-eabi-gcc-cs-c++ arm-none-eabi-newlib
```

And the [LLVM Embedded Toolchain for Arm](https://github.com/ARM-software/LLVM-embedded-toolchain-for-Arm/releases/tag/release-19.1.5) 19.1.5, which compiles Objective-C for a board. Unpack it in `/opt`, with `Linux-AArch64` in place of `Linux-x86_64` on an Arm computer such as a Raspberry Pi:

```bash
wget https://github.com/ARM-software/LLVM-embedded-toolchain-for-Arm/releases/download/release-19.1.5/LLVM-ET-Arm-19.1.5-Linux-x86_64.tar.xz
sudo tar -xJf LLVM-ET-Arm-19.1.5-Linux-x86_64.tar.xz -C /opt
```

Then give its location when you configure a board's build, such as `-D LLVM_ARM_TOOLCHAIN=/opt/LLVM-ET-Arm-19.1.5-Linux-x86_64`.

To flash and debug a board with a Debug Probe, you'll need Raspberry Pi's OpenOCD, which knows the RP2040 and RP2350 (OpenOCD's own releases don't know the RP2350). On Raspberry Pi OS, its `openocd` package is Raspberry Pi's:

```bash
sudo apt install openocd
```

Elsewhere, unpack Raspberry Pi's build from [pico-sdk-tools](https://github.com/raspberrypi/pico-sdk-tools/releases) into `/opt/openocd`, with `aarch64-lin` in place of `x86_64-lin` on an Arm computer, and install the libraries it needs: `libftdi1-2 libusb-1.0-0 libhidapi-hidraw0` with `apt`, or `libftdi libusb1 hidapi` with `dnf`:

```bash
wget https://github.com/raspberrypi/pico-sdk-tools/releases/download/v2.3.1-0/openocd-0.12.0+dev-x86_64-lin.tar.gz
sudo mkdir -p /opt/openocd
sudo tar -xzf openocd-0.12.0+dev-x86_64-lin.tar.gz -C /opt/openocd
sudo apt install libftdi1-2 libusb-1.0-0 libhidapi-hidraw0
```

Add `/opt/openocd` to your `PATH`: it finds its scripts beside it. Programming over USB, holding BOOTSEL, needs only `picotool`, which comes with picofuse, in `/opt/picofuse/bin`.

### Macintosh Dependencies

To build for the host, with [Homebrew](https://brew.sh): GCC, whose Objective-C compiler is used rather than Apple's clang, OpenSSL, and SDL3 for windows:

```bash
brew install gcc cmake pkgconf openssl@3 sdl3
```

To build for Pico boards as well, add the Arm GNU toolchain, which links:

```bash
brew install --cask gcc-arm-embedded
```

And the [LLVM Embedded Toolchain for Arm](https://github.com/ARM-software/LLVM-embedded-toolchain-for-Arm/releases/tag/release-19.1.5) 19.1.5, which compiles Objective-C for a board. Copy it from its disk image into `/opt`, where it's found without setting anything:

```bash
curl -fLO https://github.com/ARM-software/LLVM-embedded-toolchain-for-Arm/releases/download/release-19.1.5/LLVM-ET-Arm-19.1.5-Darwin-universal.dmg
hdiutil attach -mountpoint /Volumes/llvm LLVM-ET-Arm-19.1.5-Darwin-universal.dmg
sudo cp -R /Volumes/llvm/LLVM-ET-Arm-19.1.5-Darwin-universal /opt/
hdiutil detach /Volumes/llvm
```

To flash and debug a board with a Debug Probe, you'll need Raspberry Pi's OpenOCD, which knows the RP2040 and RP2350 (OpenOCD's own releases, and Homebrew's, don't know the RP2350). Unpack Raspberry Pi's build from [pico-sdk-tools](https://github.com/raspberrypi/pico-sdk-tools/releases) into `/opt/openocd`, which includes the libraries it needs:

```bash
curl -fLO https://github.com/raspberrypi/pico-sdk-tools/releases/download/v2.3.1-0/openocd-0.12.0+dev-mac.zip
sudo mkdir -p /opt/openocd
sudo unzip openocd-0.12.0+dev-mac.zip -d /opt/openocd
```

Add `/opt/openocd` to your `PATH`: it finds its scripts beside it. Programming over USB, holding BOOTSEL, needs only `picotool`, which comes with picofuse, in `/opt/picofuse/bin`.
