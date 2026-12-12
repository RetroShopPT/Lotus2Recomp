#ifndef LOTUS_PREVIEW_BRIDGE_H
#define LOTUS_PREVIEW_BRIDGE_H
#include "lotus_preview.h"
#include "classic_hid.h"
/* Used only by the separately linked hybrid build. */
uint64_t lotus_native_executions(void);
uint64_t lotus_native_fetched(void);
#endif
