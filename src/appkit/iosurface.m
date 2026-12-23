/* iosurface.m - IOSurface.framework shim.
 *
 * WebKit and CoreAnimation share GPU surfaces through IOSurface. Scion has no
 * GPU, so this is a CPU-backed surface: IOSurfaceCreate allocates a real
 * buffer, the getters report the geometry recorded at creation, and locking is
 * bookkeeping. Extra properties live in a per-surface dictionary so
 * CopyValue/SetValue round-trip. Mach-port sharing returns fake unique names
 * (Scion has no real Mach IPC). */

#import <Foundation/Foundation.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct IOSurface {
    int refs;
    uint32_t width, height, bytesPerRow, bytesPerElement, elementHeight;
    uint32_t pixelFormat, seed, id, purgeable;
    size_t allocSize;
    uint8_t *base;
    int lockCount;
    NSMutableDictionary *values;
} IOSurface;

/* ---- property key constants (data imports; consumers compare by pointer) ---- */
const CFStringRef kIOSurfaceWidth = (CFStringRef)@"IOSurfaceWidth";
const CFStringRef kIOSurfaceHeight = (CFStringRef)@"IOSurfaceHeight";
const CFStringRef kIOSurfaceBytesPerRow = (CFStringRef)@"IOSurfaceBytesPerRow";
const CFStringRef kIOSurfaceBytesPerElement = (CFStringRef)@"IOSurfaceBytesPerElement";
const CFStringRef kIOSurfaceElementHeight = (CFStringRef)@"IOSurfaceElementHeight";
const CFStringRef kIOSurfacePixelFormat = (CFStringRef)@"IOSurfacePixelFormat";
const CFStringRef kIOSurfaceAllocSize = (CFStringRef)@"IOSurfaceAllocSize";
const CFStringRef kIOSurfaceColorSpace = (CFStringRef)@"IOSurfaceColorSpace";
const CFStringRef kIOSurfaceName = (CFStringRef)@"IOSurfaceName";
const CFStringRef kIOSurfacePlaneInfo = (CFStringRef)@"IOSurfacePlaneInfo";
const CFStringRef kIOSurfacePlaneWidth = (CFStringRef)@"IOSurfacePlaneWidth";
const CFStringRef kIOSurfacePlaneHeight = (CFStringRef)@"IOSurfacePlaneHeight";
const CFStringRef kIOSurfacePlaneBytesPerRow = (CFStringRef)@"IOSurfacePlaneBytesPerRow";
const CFStringRef kIOSurfacePlaneOffset = (CFStringRef)@"IOSurfacePlaneOffset";
const CFStringRef kIOSurfacePlaneSize = (CFStringRef)@"IOSurfacePlaneSize";

static uint32_t g_next_id = 1;
#define MAX_SURFACES 256
static IOSurface *g_surfaces[MAX_SURFACES];

static uint32_t num(id v, uint32_t dflt) { return v ? (uint32_t)[(NSNumber *)v unsignedIntValue] : dflt; }

IOSurface *IOSurfaceCreate(CFDictionaryRef properties) {
    NSDictionary *d = (NSDictionary *)properties;
    IOSurface *s = (IOSurface *)calloc(1, sizeof *s);
    s->refs = 1;
    s->width = num([d objectForKey:(id)kIOSurfaceWidth], 1);
    s->height = num([d objectForKey:(id)kIOSurfaceHeight], 1);
    s->bytesPerElement = num([d objectForKey:(id)kIOSurfaceBytesPerElement], 4);
    s->elementHeight = num([d objectForKey:(id)kIOSurfaceElementHeight], 1);
    s->bytesPerRow = num([d objectForKey:(id)kIOSurfaceBytesPerRow], s->width * s->bytesPerElement);
    s->allocSize = (size_t)num([d objectForKey:(id)kIOSurfaceAllocSize], 0);
    if (!s->allocSize) s->allocSize = (size_t)s->bytesPerRow * (s->height / (s->elementHeight ? s->elementHeight : 1));
    if (!s->allocSize) s->allocSize = 4096;
    s->pixelFormat = num([d objectForKey:(id)kIOSurfacePixelFormat], 0x42475241 /* 'BGRA' */);
    s->base = (uint8_t *)calloc(1, s->allocSize);
    s->seed = 1;
    s->id = g_next_id++;
    s->values = [(NSMutableDictionary *)[NSMutableDictionary alloc] init];
    if (d) for (id k in d) [(NSMutableDictionary *)s->values setObject:[d objectForKey:k] forKey:k];
    for (int i = 0; i < MAX_SURFACES; i++) if (!g_surfaces[i]) { g_surfaces[i] = s; break; }
    return s;
}

size_t IOSurfaceGetAllocSize(IOSurface *s) { return s ? s->allocSize : 0; }
void *IOSurfaceGetBaseAddress(IOSurface *s) { return s ? s->base : 0; }
size_t IOSurfaceGetBytesPerRow(IOSurface *s) { return s ? s->bytesPerRow : 0; }
size_t IOSurfaceGetWidth(IOSurface *s) { return s ? s->width : 0; }
size_t IOSurfaceGetHeight(IOSurface *s) { return s ? s->height : 0; }
size_t IOSurfaceGetBytesPerRowOfPlane(IOSurface *s, size_t plane) { return s ? s->bytesPerRow : 0; }
size_t IOSurfaceGetWidthOfPlane(IOSurface *s, size_t plane) { return s ? s->width : 0; }
size_t IOSurfaceGetHeightOfPlane(IOSurface *s, size_t plane) { return s ? s->height : 0; }
uint32_t IOSurfaceGetPixelFormat(IOSurface *s) { return s ? s->pixelFormat : 0; }
uint32_t IOSurfaceGetID(IOSurface *s) { return s ? s->id : 0; }
uint32_t IOSurfaceGetSeed(IOSurface *s) { return s ? s->seed : 0; }
int IOSurfaceIsInUse(IOSurface *s) { return s && s->lockCount > 0; }

int IOSurfaceLock(IOSurface *s, uint32_t options, uint32_t *seed) {
    if (!s) return -1; /* kIOReturnError */
    s->lockCount++;
    if (seed) *seed = s->seed;
    return 0; /* kIOReturnSuccess */
}
int IOSurfaceUnlock(IOSurface *s, uint32_t options, uint32_t *seed) {
    if (!s) return -1;
    if (s->lockCount > 0) s->lockCount--;
    if (seed) *seed = s->seed;
    return 0;
}

uint32_t IOSurfaceCreateMachPort(IOSurface *s) { return s ? 0x300 + s->id : 0; }
IOSurface *IOSurfaceLookupFromMachPort(uint32_t port) {
    for (int i = 0; i < MAX_SURFACES; i++)
        if (g_surfaces[i] && 0x300 + g_surfaces[i]->id == port) return g_surfaces[i];
    return 0;
}

int IOSurfaceSetPurgeable(IOSurface *s, uint32_t newState, uint32_t *oldState) {
    if (!s) return -1;
    if (oldState) *oldState = s->purgeable;
    s->purgeable = newState;
    return 0;
}
int IOSurfaceSetOwnershipIdentity(IOSurface *s, uint32_t task_id_token, uint32_t flags) { return 0; }

CFTypeRef IOSurfaceCopyValue(IOSurface *s, CFStringRef key) {
    if (!s || !key) return 0;
    id v = [(NSDictionary *)s->values objectForKey:(id)key];
    return v ? (CFTypeRef)[v retain] : 0;
}
void IOSurfaceSetValue(IOSurface *s, CFStringRef key, CFTypeRef value) {
    if (!s || !key) return;
    if (value) [(NSMutableDictionary *)s->values setObject:(id)value forKey:(id)key];
    else [(NSMutableDictionary *)s->values removeObjectForKey:(id)key];
}

size_t IOSurfaceGetPropertyMaximum(CFStringRef property) { return 16384; }
size_t IOSurfaceGetPropertyAlignment(CFStringRef property) { return 16; }
size_t IOSurfaceAlignProperty(CFStringRef property, size_t value) {
    size_t a = property ? IOSurfaceGetPropertyAlignment(property) : 16;
    return (value + a - 1) & ~(a - 1);
}
