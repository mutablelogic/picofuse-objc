#pragma once
#include <Application/Application.h>

@interface NXApplication (Main)

// The command line and the flags' values, from NXApplicationMain
- (void)setEnvironment:(NXEnvironment *)environment flags:(NXMap *)flags;

// The devices, from NXApplicationMain, which is retained
- (void)setDeviceManager:(NXDeviceManager *)deviceManager;

// The files, from NXApplicationMain, which is retained
- (void)setFileManager:(NXFileManager *)fileManager;

// YES to poll picofuse's hardware from the run loop, which feeds the watchdog
- (void)setHardware:(BOOL)hardware;

// YES if the watchdog restarted the device, which the delegate is told when it starts
- (void)setWatchdogReset:(BOOL)reset;

// Terminates it on a signal, which the delegate is told
- (void)terminateWithSignal:(int)signal;

@end

// For other frameworks, such as Graphics: adds a function the run loop calls on worker 0
// each time it polls, after HID, which is after each event it dispatches there, or
// every 50 ms without one. Adding one twice adds it once. Returns NO if there's no room.
BOOL NXApplicationAddPoll(void (*poll)(void));

// For other frameworks, such as Network: the lock the run loop holds while it polls
// picofuse's hardware, which a framework holds to change hardware which that polls,
// such as the Wi-Fi radio's mode, so the two don't overlap. Take a framework's own
// lock first, if it has one, and then this.
id NXApplicationHardwareLock(void);
