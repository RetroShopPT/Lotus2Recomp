#ifndef LOTUS_PREVIEW_BRIDGE_H
#define LOTUS_PREVIEW_BRIDGE_H
#include "lotus_preview.h"
#ifdef LOTUS_FAITHFUL
#include "../qualification/faithful/controls.h"
#endif
#include "classic_hid.h"
#include "display_compare.h"
#ifdef LOTUS_ARK_PAULA
#include "paula_studio_bridge.h"
#endif
/* Used only by the separately linked hybrid build. */
void lotus_native_set_enabled(int enabled);
uint64_t lotus_native_executions(void);
uint64_t lotus_native_fetched(void);
#endif
