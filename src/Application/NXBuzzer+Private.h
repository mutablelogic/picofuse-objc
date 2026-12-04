#pragma once
#include <Application/Application.h>
#include <picofuse/hw.h>

@interface NXBuzzer (Private)
// For other frameworks: a buzzer which something else owns, such as a device, which it
// retains, so the buzzer is there while this is. It isn't freed, or silenced, with this.
+ (NXBuzzer *)buzzerWithBuzzer:(hw_buzzer_t *)buzzer owner:(id)owner;
@end
