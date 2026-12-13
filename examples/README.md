# Examples

Small programs using the Application framework, and the Devices framework for bricks, built against an installation of picofuse and picofuse-objc. They're installed with it, in `examples`, such as `/opt/picofuse/examples`.

| Example | What it does | Mac | Linux | Pico boards |
| --- | --- | --- | --- | --- |
| [audioplayer](audioplayer) | Plays an eight-second MP3 clip built into it, over and over, printing the position every second, until it's interrupted | Yes, through SDL | Yes, through SDL | A Pimoroni Pico Audio Pack on a Pico LiPo (`picolipo.json`) or Pico LiPo 2 XL W (`picolipo2xl.json`) |
| [audiostreamer](audiostreamer) | Plays an internet radio station's MP3 stream, FIP by default or an http:// URL given, until it's interrupted | Yes, through SDL | Yes, through SDL | A Pimoroni Pico Audio Pack on a Pico LiPo 2 XL W (`picolipo2xl.json`), joining `WIFI_SSID` with `WIFI_PASSWORD` from the build's environment |
| [audiotones](audiotones) | Plays a chord progression on five voices at once, a bass, a chord spread from left to right, and an arpeggio over them, until it's interrupted | Yes, through SDL | Yes, through SDL | A Pimoroni Pico Audio Pack on a Pico LiPo (`picolipo.json`) or Pico LiPo 2 XL W (`picolipo2xl.json`) |
| [blink](blink) | Blinks the board's LED until it's interrupted | No LED | Yes, with an `ACT` or `led0` LED, such as a Raspberry Pi, as root or with [a udev rule](#leds-on-linux) | Yes, every 250ms, until it's turned off |
| [bricks](bricks) | A ball breaks bricks on a display until it's interrupted, and the wall's built again once they're gone. Dragging moves the ball, and Escape or closing the window quits | Yes, in a window | Yes, in a window, on the whole screen without a window system, or on a Waveshare e-paper HAT | A Pimoroni Pico Display Pack, Inky Pack or Presto, and a Qw/ST Pad |
| [helloworld](helloworld) | Prints "Hello world", then quits | Yes | Yes | Yes |
| [sensors](sensors) | Logs sensors' readings every two seconds: a BME680, or a Multi-Sensor Stick's BME280, LTR559 and LSM6DS3 | No I2C | Yes, on the I2C bus (`host.json`) | A Pimoroni Pico LiPo (`picolipo.json`, `picolipo-stick.json`) |
| [slideshow](slideshow) | Shows the JPEGs on an SD card, fitted to the display, moving on every eight seconds, or with a tap, a click or the arrow keys. A card can be swapped while it runs, and a Presto beeps as it goes in and out | Yes, in a window, from a FAT image, `sd.img` | Yes, in a window or on the whole screen, from `sd.img` | A Pimoroni Presto, from its SD card slot (`presto.json`) |
| [temperature](temperature) | Prints the temperature whenever it changes | No sensor | Yes, with a thermal zone or hwmon sensor | Yes, the chip's own sensor, at a 1 second interval |
| [userbutton](userbutton) | Prints when the user button is pressed or released | No button | No button | Only boards with a button, such as the Presto and the Pimoroni LiPo |

Each runs a worker on every core, with `NXApplicationFeatureMulticore`, so a timer's firings, input and drawing can be handled at the same time on different cores: an example whose delegate keeps state, such as slideshow, uses `@synchronized` for it.

Where there's no LED, sensor, button or display, the example prints that and quits with status 1. blink's `--interval`, `-i` is how long the LED is on, and off, for, such as `100ms`, which is 250ms by default.

## Building

Each example, and this directory, has a Makefile: `make` builds for the host in `build/host/`, and `make DEVICES=pico_w` for a board in `build/pico_w/`, or with one of bricks' JSON files, such as `make DEVICES=presto`. `make clean` removes them. Copy an example, such as helloworld, to start a project of your own.

Or with CMake, all of them, for the Mac or Linux:

```sh
cmake -S /opt/picofuse/examples -B build/host
cmake --build build/host
build/host/helloworld/helloworld
```

Or just one, with `cmake -S /opt/picofuse/examples/helloworld -B build/host`.

For a Pico board, add `-D DEVICES=pico_w` or another board, or a JSON file of bricks', such as `-D DEVICES=presto`, in a build folder of its own, such as `-B build/pico_w`. That makes `build/pico_w/helloworld/helloworld.elf`, which can be flashed in one of three ways:

- **Over USB, with picotool:** hold BOOTSEL while plugging the board in, then load the ELF and run it:

  ```sh
  picotool load -x build/pico_w/helloworld/helloworld.elf
  ```

- **Over USB, as a UF2 file:** make one with picotool, then copy it to the drive which the board appears as in BOOTSEL mode, such as `RPI-RP2`:

  ```sh
  picotool uf2 convert build/pico_w/helloworld/helloworld.elf build/pico_w/helloworld/helloworld.uf2
  ```

- **With a debug probe, with openocd:** the target is `target/rp2040.cfg` for an RP2040 board such as the Pico W, or `target/rp2350.cfg` for an RP2350 board such as the Pico 2:

  ```sh
  openocd -f interface/cmsis-dap.cfg -f target/rp2040.cfg -c "adapter speed 5000" \
    -c "program build/pico_w/helloworld/helloworld.elf verify reset exit"
  ```

bricks has a JSON file for each display it's built for, with its board, if it isn't for the host, and its settings: `host.json` (a window, or else the whole screen), `presto.json`, `picodisplay114.json`, `picodisplay280.json`, `inkypack.json`, `waveshare750.json` and `waveshare970.json`, and `picolipo-pad.json`, a Pimoroni Pico LiPo with a 1.14" Display Pack and a Qw/ST Pad. Choose one with `-D DEVICES=presto`, which is for the board it names, so it needs no `PICO_BOARD`. Edit a file for your own board or panel, such as the 9.7" HAT's `"vcom"`, in volts from its cable, or `"fast"`, false for partial refreshes in grays.

bricks in a window needs SDL3 where it's built and run, as picofuse's display libraries link it: `brew install sdl3` on a Mac, `sudo apt install libsdl3-dev` on Debian trixie or Ubuntu 26.04, or `sudo dnf install SDL3-devel` on Fedora. Without it, building every example fails at bricks, so build the others one by one.

The examples are built against `/opt/picofuse`, or the installation `PICOFUSE_SDK` names, with `-D PICOFUSE_SDK=<dir>` or in the environment. On a Mac, GCC comes from Homebrew, or set `-D CMAKE_C_COMPILER` to use another compiler.

## Running on a board

Logging output (stdout) goes over the board's USB port, as a serial port, such as `/dev/cu.usbmodem*` on a
Mac or `/dev/ttyACM*` on Linux. A program waits up to a second for a terminal to open the port when it
starts, so open one straight after flashing, or leave open one which reconnects, such as `tio`.

This needs the board's picofuse to have been built from mutablelogic/picofuse#67 or later, which waits for the terminal and halts cleanly. Without it, output is lost before a terminal opens the port, and an example which quits faults. Building an example doesn't rebuild picofuse.

## LEDs on Linux

Linux's LEDs, such as a Raspberry Pi's `ACT`, are only writable by root. To control them as a user in the `gpio` group, add this udev rule in `/etc/udev/rules.d/99-leds.rules`:

```
SUBSYSTEM=="leds", ACTION=="add", RUN+="/bin/sh -c 'chgrp gpio /sys%p/brightness /sys%p/trigger && chmod g+w /sys%p/brightness /sys%p/trigger'"
```

It takes effect at the next boot, or straight away with `sudo udevadm trigger --subsystem-match=leds --action=add`. Anyone in `gpio` can then change any LED.
