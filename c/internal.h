#ifndef ECHO_MTL_INTERNAL_H
#define ECHO_MTL_INTERNAL_H

#import "mtl.h"

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

#include <TargetConditionals.h>
#include <string.h>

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
