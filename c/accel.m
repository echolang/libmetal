#import "internal.h"

#include <stddef.h>

_Static_assert(sizeof(mtl_accel_triangles) == 64, "mtl_accel_triangles layout drifted from AbiAccelTriangles");
_Static_assert(sizeof(mtl_accel_primitive) == 16, "mtl_accel_primitive layout drifted from AbiAccelPrimitive");
_Static_assert(sizeof(mtl_accel_instances) == 48, "mtl_accel_instances layout drifted from AbiAccelInstances");
_Static_assert(sizeof(MTLIndirectAccelerationStructureInstanceDescriptor) == 72, "indirect instance descriptor is not 72 bytes");

int32_t mtl_device_supports_raytracing(void *device)
{
    id<MTLDevice> d = mtl_id(device);
    return d.supportsRaytracing ? 1 : 0;
}

int32_t mtl_device_supports_raytracing_from_render(void *device)
{
    id<MTLDevice> d = mtl_id(device);
    if (@available(macOS 12.0, iOS 15.0, tvOS 15.0, *)) {
        return d.supportsRaytracingFromRender ? 1 : 0;
    }

    return 0;
}

int32_t mtl_device_supports_family(void *device, uint32_t family)
{
    id<MTLDevice> d = mtl_id(device);
    return [d supportsFamily:(MTLGPUFamily)family] ? 1 : 0;
}

static MTLPrimitiveAccelerationStructureDescriptor *mtl_primitive_desc(const mtl_accel_primitive *desc)
{
    NSMutableArray<MTLAccelerationStructureTriangleGeometryDescriptor *> *geometries =
        [NSMutableArray arrayWithCapacity:desc->count];
    for (uint32_t i = 0; i < desc->count; i++) {
        const mtl_accel_triangles *g = &desc->geometries[i];
        MTLAccelerationStructureTriangleGeometryDescriptor *gd =
            [MTLAccelerationStructureTriangleGeometryDescriptor descriptor];
        gd.vertexBuffer = mtl_id(g->vertex_buffer);
        gd.vertexBufferOffset = (NSUInteger)g->vertex_offset;
        gd.vertexStride = (NSUInteger)g->vertex_stride;
        gd.vertexFormat = (MTLAttributeFormat)g->vertex_format;
        gd.indexBuffer = mtl_id(g->index_buffer);
        gd.indexBufferOffset = (NSUInteger)g->index_offset;
        gd.indexType = (MTLIndexType)g->index_type;
        gd.triangleCount = (NSUInteger)g->triangle_count;
        gd.opaque = g->opaque != 0;
        gd.allowDuplicateIntersectionFunctionInvocation = g->opaque != 0;
        [geometries addObject:gd];
    }

    MTLPrimitiveAccelerationStructureDescriptor *pd = [MTLPrimitiveAccelerationStructureDescriptor descriptor];
    pd.geometryDescriptors = geometries;
    pd.usage = (MTLAccelerationStructureUsage)desc->usage;
    return pd;
}

static MTLIndirectInstanceAccelerationStructureDescriptor *mtl_instance_desc(const mtl_accel_instances *desc)
{
    MTLIndirectInstanceAccelerationStructureDescriptor *id_ = [MTLIndirectInstanceAccelerationStructureDescriptor descriptor];
    id_.instanceDescriptorBuffer = mtl_id(desc->instance_buffer);
    id_.instanceDescriptorBufferOffset = (NSUInteger)desc->instance_offset;
    id_.instanceDescriptorStride = (NSUInteger)desc->instance_stride;
    id_.instanceDescriptorType = MTLAccelerationStructureInstanceDescriptorTypeIndirect;
    id_.maxInstanceCount = (NSUInteger)desc->max_instances;
    if (desc->count_buffer != NULL) {
        id_.instanceCountBuffer = mtl_id(desc->count_buffer);
        id_.instanceCountBufferOffset = (NSUInteger)desc->count_offset;
    }

    id_.usage = (MTLAccelerationStructureUsage)desc->usage;
    return id_;
}

static void mtl_write_sizes(MTLAccelerationStructureSizes s, mtl_accel_sizes *out)
{
    out->size = (uint64_t)s.accelerationStructureSize;
    out->build_scratch = (uint64_t)s.buildScratchBufferSize;
    out->refit_scratch = (uint64_t)s.refitScratchBufferSize;
}

void mtl_device_accel_sizes_primitive(void *device, const mtl_accel_primitive *desc, mtl_accel_sizes *out)
{
    @autoreleasepool {
        id<MTLDevice> d = mtl_id(device);
        mtl_write_sizes([d accelerationStructureSizesWithDescriptor:mtl_primitive_desc(desc)], out);
    }
}

void mtl_device_accel_sizes_instances(void *device, const mtl_accel_instances *desc, mtl_accel_sizes *out)
{
    @autoreleasepool {
        id<MTLDevice> d = mtl_id(device);
        mtl_write_sizes([d accelerationStructureSizesWithDescriptor:mtl_instance_desc(desc)], out);
    }
}

void *mtl_device_new_accel(void *device, uint64_t size, const char *label)
{
    @autoreleasepool {
        id<MTLDevice> d = mtl_id(device);
        id<MTLAccelerationStructure> a = [d newAccelerationStructureWithSize:(NSUInteger)size];
        if (a != nil && label != NULL) {
            a.label = mtl_label(label);
        }

        return mtl_retain_id(a);
    }
}

uint64_t mtl_accel_size(void *accel)
{
    id<MTLAccelerationStructure> a = mtl_id(accel);
    return (uint64_t)a.size;
}

uint64_t mtl_accel_resource_id(void *accel)
{
    id<MTLAccelerationStructure> a = mtl_id(accel);
    return a.gpuResourceID._impl;
}

uint64_t mtl_buffer_gpu_address(void *buffer)
{
    id<MTLBuffer> b = mtl_id(buffer);
    return (uint64_t)b.gpuAddress;
}

void *mtl_command_accel_pass(void *cmd, const mtl_compute_pass *pass)
{
    @autoreleasepool {
        id<MTLCommandBuffer> c = mtl_id(cmd);

        if (pass == NULL || pass->sample.sample_buffer == NULL) {
            return mtl_retain_id([c accelerationStructureCommandEncoder]);
        }

        MTLAccelerationStructurePassDescriptor *pd = [MTLAccelerationStructurePassDescriptor accelerationStructurePassDescriptor];
        MTLAccelerationStructurePassSampleBufferAttachmentDescriptor *sa = pd.sampleBufferAttachments[0];
        sa.sampleBuffer = mtl_id(pass->sample.sample_buffer);
        sa.startOfEncoderSampleIndex = (NSUInteger)pass->sample.index[0];
        sa.endOfEncoderSampleIndex = (NSUInteger)pass->sample.index[1];
        return mtl_retain_id([c accelerationStructureCommandEncoderWithDescriptor:pd]);
    }
}

void mtl_accel_end(void *enc)
{
    @autoreleasepool {
        id<MTLAccelerationStructureCommandEncoder> e = mtl_id(enc);
        [e endEncoding];
    }
}

void mtl_accel_set_label(void *enc, const char *label)
{
    mtl_encoder_set_label(mtl_id(enc), label);
}

void mtl_accel_push_debug_group(void *enc, const char *label)
{
    mtl_encoder_push_debug_group(mtl_id(enc), label);
}

void mtl_accel_pop_debug_group(void *enc)
{
    mtl_encoder_pop_debug_group(mtl_id(enc));
}

void mtl_accel_sample_counters(void *enc, void *buf, uint64_t index, int32_t barrier)
{
    mtl_encoder_sample_counters(mtl_id(enc), buf, index, barrier);
}

void mtl_accel_build_primitive(void *enc, void *accel, const mtl_accel_primitive *desc, void *scratch, uint64_t scratch_offset)
{
    @autoreleasepool {
        id<MTLAccelerationStructureCommandEncoder> e = mtl_id(enc);
        [e buildAccelerationStructure:mtl_id(accel)
                           descriptor:mtl_primitive_desc(desc)
                        scratchBuffer:mtl_id(scratch)
                  scratchBufferOffset:(NSUInteger)scratch_offset];
    }
}

void mtl_accel_build_instances(void *enc, void *accel, const mtl_accel_instances *desc, void *scratch, uint64_t scratch_offset)
{
    @autoreleasepool {
        id<MTLAccelerationStructureCommandEncoder> e = mtl_id(enc);
        [e buildAccelerationStructure:mtl_id(accel)
                           descriptor:mtl_instance_desc(desc)
                        scratchBuffer:mtl_id(scratch)
                  scratchBufferOffset:(NSUInteger)scratch_offset];
    }
}

void mtl_accel_refit_primitive(
    void *enc,
    void *source,
    const mtl_accel_primitive *desc,
    void *destination,
    void *scratch,
    uint64_t scratch_offset)
{
    @autoreleasepool {
        id<MTLAccelerationStructureCommandEncoder> e = mtl_id(enc);
        // a null destination refits in place
        [e refitAccelerationStructure:mtl_id(source)
                           descriptor:mtl_primitive_desc(desc)
                          destination:destination != NULL ? mtl_id(destination) : nil
                        scratchBuffer:mtl_id(scratch)
                  scratchBufferOffset:(NSUInteger)scratch_offset];
    }
}

void mtl_accel_write_compacted_size(void *enc, void *accel, void *buffer, uint64_t offset)
{
    id<MTLAccelerationStructureCommandEncoder> e = mtl_id(enc);
    // a uint64 at offset
    [e writeCompactedAccelerationStructureSize:mtl_id(accel)
                                      toBuffer:mtl_id(buffer)
                                        offset:(NSUInteger)offset
                                  sizeDataType:MTLDataTypeULong];
}

void mtl_accel_copy_compact(void *enc, void *source, void *destination)
{
    id<MTLAccelerationStructureCommandEncoder> e = mtl_id(enc);
    [e copyAndCompactAccelerationStructure:mtl_id(source) toAccelerationStructure:mtl_id(destination)];
}

void mtl_compute_set_accel(void *enc, void *accel, uint32_t index)
{
    id<MTLComputeCommandEncoder> e = mtl_id(enc);
    [e setAccelerationStructure:mtl_id(accel) atBufferIndex:(NSUInteger)index];
}

void mtl_render_set_fragment_accel(void *enc, void *accel, uint32_t index)
{
    id<MTLRenderCommandEncoder> e = mtl_id(enc);
    [e setFragmentAccelerationStructure:mtl_id(accel) atBufferIndex:(NSUInteger)index];
}

void *mtl_device_new_residency_set(void *device, uint64_t capacity, const char *label, char *err, size_t err_cap)
{
    @autoreleasepool {
        if (err != NULL && err_cap > 0) {
            err[0] = 0;
        }

        if (@available(macOS 15.0, iOS 18.0, tvOS 18.0, *)) {
            id<MTLDevice> d = mtl_id(device);
            MTLResidencySetDescriptor *rd = [[MTLResidencySetDescriptor alloc] init];
            rd.initialCapacity = (NSUInteger)capacity;
            rd.label = mtl_label(label);
            NSError *error = nil;
            id<MTLResidencySet> set = [d newResidencySetWithDescriptor:rd error:&error];
            if (set == nil) {
                mtl_copy_error(error, err, err_cap);
                return NULL;
            }

            return mtl_retain_id(set);
        }

        if (err != NULL && err_cap > 0) {
            strncpy(err, "residency sets need macOS 15", err_cap - 1);
            err[err_cap - 1] = 0;
        }

        return NULL;
    }
}

void mtl_residency_add(void *set, void *allocation)
{
    if (@available(macOS 15.0, iOS 18.0, tvOS 18.0, *)) {
        id<MTLResidencySet> s = mtl_id(set);
        [s addAllocation:mtl_id(allocation)];
    }
}

void mtl_residency_remove(void *set, void *allocation)
{
    if (@available(macOS 15.0, iOS 18.0, tvOS 18.0, *)) {
        id<MTLResidencySet> s = mtl_id(set);
        [s removeAllocation:mtl_id(allocation)];
    }
}

void mtl_residency_commit(void *set)
{
    @autoreleasepool {
        if (@available(macOS 15.0, iOS 18.0, tvOS 18.0, *)) {
            id<MTLResidencySet> s = mtl_id(set);
            [s commit];
        }
    }
}

void mtl_residency_request(void *set)
{
    @autoreleasepool {
        if (@available(macOS 15.0, iOS 18.0, tvOS 18.0, *)) {
            id<MTLResidencySet> s = mtl_id(set);
            [s requestResidency];
        }
    }
}

uint64_t mtl_residency_allocated_size(void *set)
{
    if (@available(macOS 15.0, iOS 18.0, tvOS 18.0, *)) {
        id<MTLResidencySet> s = mtl_id(set);
        return (uint64_t)s.allocatedSize;
    }

    return 0;
}

void mtl_queue_add_residency_set(void *queue, void *set)
{
    if (@available(macOS 15.0, iOS 18.0, tvOS 18.0, *)) {
        id<MTLCommandQueue> q = mtl_id(queue);
        [q addResidencySet:mtl_id(set)];
    }
}

void mtl_queue_remove_residency_set(void *queue, void *set)
{
    if (@available(macOS 15.0, iOS 18.0, tvOS 18.0, *)) {
        id<MTLCommandQueue> q = mtl_id(queue);
        [q removeResidencySet:mtl_id(set)];
    }
}

void mtl_command_use_residency_set(void *cmd, void *set)
{
    if (@available(macOS 15.0, iOS 18.0, tvOS 18.0, *)) {
        id<MTLCommandBuffer> c = mtl_id(cmd);
        [c useResidencySet:mtl_id(set)];
    }
}
