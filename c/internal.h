#ifndef ECHO_MTL_INTERNAL_H
#define ECHO_MTL_INTERNAL_H

#import "mtl.h"

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

#include <TargetConditionals.h>
#include <string.h>

/*
 * A caller of this ABI has no autorelease pool, so what Metal autoreleases on
 * its thread would live until the thread ends: every encoder and label, and
 * every drawable with the mach port of its IOSurface event. Any function here
 * that creates, labels, commits, waits or releases runs in an @autoreleasepool
 * of its own and hands out +1 references. Encoder state, draws and plain
 * getters autorelease nothing and stay bare.
 */

void mtl_copy_nsstring(NSString *s, char *buf, size_t cap);
void mtl_copy_error(NSError *err, char *buf, size_t cap);
id mtl_id(void *p);
void *mtl_retain_id(id obj);

/* shared by every encoder kind (command.m, accel.m) */
NSString *mtl_label(const char *label);
void mtl_encoder_set_label(id<MTLCommandEncoder> e, const char *label);
void mtl_encoder_push_debug_group(id<MTLCommandEncoder> e, const char *label);
void mtl_encoder_pop_debug_group(id<MTLCommandEncoder> e);
void mtl_encoder_sample_counters(id e, void *buf, uint64_t index, int32_t barrier);

#endif
