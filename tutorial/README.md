# PicoFuse: Objective-C Framework for Event-Driven Embedded System Development

PicoFuse is a framework for event-driven embedded system development, providing abstractions for displays, input handling, and UI components in a lightweight and efficient manner, targetting Raspberry Pi systems, such as the RP2040, RP2350, and other boards from the Raspberry Pi family running Raspberry Pi OS.

See the [installation instructions](INSTALLATION.md) for setting up PicoFuse on your system.

## What is Objective-C?

Objective-C is a general-purpose, object-oriented programming language that adds Smalltalk-style messaging to the C programming language. It's presently used primarily for macOS and iOS development, but is being
superceeded by Swift for Apple platforms.

For an introduction to Objective-C:
<https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/ProgrammingWithObjectiveC/Introduction/Introduction.html>

Whilst Objective-C has traditionally been associated with Apple platforms, its C compatibility makes it suitable for embedded systems development as well. The Object-oriented features of Objective-C allow for modular and reusable code, with an event-based architecture that fits well with the requirements of embedded systems.

## Requirements

You'll require a host system running Linux or macOS with the necessary development tools and libraries installed. For debugging, it's useful to have a Debug Probe compatible with the Raspberry Pi boards you are using.

### Supported Macintosh and Linux Hosts

Any Macintosh system running macOS should work, but it will require
[Homebrew](https://brew.sh) installed for managing dependencies.
For displays, SDL3 is used for window management and input handling.

Any Debian- or Fedora-based Linux system on AMD64 or ARM64 should work, including Raspberry Pi OS. For displays, SDL3 is used, or a framebuffer-based device can be utilized for direct rendering.

### Supported Pico Boards

All the boards that the [Pico SDK supports](https://github.com/raspberrypi/pico-sdk/tree/master/src/boards/include/boards) should theoretically be compatible with PicoFuse, but not all are presently compiled as targets.

Similarly, not all input and display devices are supported out of the box.
If your board or device is not supported, raise an issue in the [PicoFuse repository](https://github.com/mutablelogic/picofuse/issues), or a pull request with the necessary support.

### Toolchains

What is the toolchain?

* CMake
* GCC or Clang compiler for the host
* ARM GCC toolchain for the Pico boards
* OpenOCD for debugging with a Debug Probe
* Python for running Pico SDK scripts

## Hello, World

A typical "Hello, World" program in PicoFuse might look like this:

```objc
#include <Application/Application.h>
#import "HelloWorld.h"

@implementation HelloWorld

- (void)applicationDidStart:(NXApplication *)application watchdogReset:(BOOL)reset {
  (void)reset;
  NXLog(@"Hello world");
  [application terminateWithStatus:0];
}

@end

```

You can see the full example in the [examples/helloworld](../examples/helloworld) directory:

* The `HelloWorld.m` file contains the implementation of the `HelloWorld` class;
  * The `@implementation` of the `HelloWorld` class consists of one or more methods which are called;
  * The framework handles the application lifecycle, calling the appropriate methods such as `applicationDidStart:watchdogReset:` when the application starts.
  * The application can be terminated by calling `[application terminateWithStatus:]`.
  * Square brackets deliniate a method call to a specific object, with named arguments.

* There's also a `HelloWorld.h` file that declares the `HelloWorld` class and its conformance to the `NXApplicationDelegate` protocol, a `main.m` file that contains the entry point of the application, and a `CMakeLists.txt` file for building the project.

### Building and running the examples

Assuming you have a [working PicoFuse installation](INSTALLATION.md), you can build all
the examples for your host computer using the following commands, assuming your installation is in `/opt/picofuse`:

```sh
cmake -S /opt/picofuse/examples -B build 
cmake --build build
```

If your installation isn't in `/opt/picofuse`, set `PICOFUSE_SDK` to it, with `-D PICOFUSE_SDK=<dir>` or in the environment.
To run any example, use `./build/helloworld/helloworld`

To compile for a supported Pico board, you need to specify the target board using the `-D DEVICES` option. For example, to compile for the Pimoroni Presto, you would use:

```sh
cmake -S /opt/picofuse/examples -B build -D DEVICES=pimoroni_presto
cmake --build build
```

To upload any example to a supported Pico board, use `picotool`:

```sh
/opt/picofuse/bin/picotool load -x build/helloworld/helloworld.elf
```

There's further information on the examples [here](../examples/README.md).

## Features of PicoFuse

PicoFuse provides a framework for building applications for the Raspberry Pi Pico and other supported boards. Some of its key features include:

* Supports the Raspberry Pi, Pico, Pico2 and WiFi variants.
* Application lifecycle management, including start, stop, and watchdog reset handling.
* Support for various features across different Pico and Linux platforms: GPIO, I2C, SPI, UART, ADC, Infrared, PWM, and more.
* Event-driven programming model for handling asynchronous events, across all cores.
* Support for various input and display devices, including SDL, Framebuffer, and other platform-specific interfaces.
* Networking support with DNS, MQTT, HTTP, DHCP (for access point support) and NTP.
* Write once and run across different platforms with minimal adaption.

Soon:

* Infrared remote control support.
* Flash and Filesystem support, including SD cards and mass storage.
* Bluetooth support.
* Fonts, bitmap and vector graphics, and UI layout and widgets.
* OTA Firmware updates.
* Audio input and output support.
* TLS support using mbedTLS.
