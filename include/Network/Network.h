/**
 * @file Network.h
 * @brief The Network framework: the Wi-Fi radio, the networks it finds and joins,
 * host names' addresses, TCP connections and listeners, and the time from an NTP
 * server.
 * @defgroup Network Network Framework
 * @ingroup objc
 *
 * It includes the Application framework, which it builds on.
 */
#pragma once
#include <Application/Application.h>

#include "NXWirelessNetwork.h"
#include "NXNetworkEvent.h"
#include "NXNetworkInterface.h"
#include "NXNetworkResolver.h"
#include "NXNetworkConnection.h"
#include "NXNetworkListener.h"
#include "NXNetworkTime.h"
