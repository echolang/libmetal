#pragma clang diagnostic ignored "-Wmissing-prototypes"

#include <metal_stdlib>
#include <simd/simd.h>
#if __METAL_VERSION__ >= 230
#include <metal_raytracing>
using namespace metal::raytracing;
#endif

using namespace metal;

intersection_params spvMakeIntersectionParams(uint flags)
{
    intersection_params ip;
    if ((flags & 1) != 0)
        ip.force_opacity(forced_opacity::opaque);
    if ((flags & 2) != 0)
        ip.force_opacity(forced_opacity::non_opaque);
    if ((flags & 4) != 0)
        ip.accept_any_intersection(true);
    if ((flags & 16) != 0)
        ip.set_triangle_cull_mode(triangle_cull_mode::back);
    if ((flags & 32) != 0)
        ip.set_triangle_cull_mode(triangle_cull_mode::front);
    if ((flags & 64) != 0)
        ip.set_opacity_cull_mode(opacity_cull_mode::opaque);
    if ((flags & 128) != 0)
        ip.set_opacity_cull_mode(opacity_cull_mode::non_opaque);
    if ((flags & 256) != 0)
        ip.set_geometry_cull_mode(geometry_cull_mode::triangle);
    if ((flags & 512) != 0)
        ip.set_geometry_cull_mode(geometry_cull_mode::bounding_box);
    return ip;
}

struct P
{
    float4 dir;
};

struct Out
{
    float hits[1];
};

constant uint3 gl_WorkGroupSize [[maybe_unused]] = uint3(8u, 8u, 1u);

kernel void main0(device Out& _103 [[buffer(0)]], constant P& _50 [[buffer(1)]], raytracing::acceleration_structure<raytracing::instancing> scene [[buffer(15)]], uint3 gl_GlobalInvocationID [[thread_position_in_grid]])
{
    uint2 p = gl_GlobalInvocationID.xy;
    float3 o = float3((float(p.x) / 8.0) - 0.5, (float(p.y) / 8.0) - 0.5, -1.0);
    raytracing::intersection_query<raytracing::instancing, raytracing::triangle_data> q;
    q.reset(ray(o, _50.dir.xyz, 0.0, 100.0), scene, 255u, spvMakeIntersectionParams(4u));
    for (;;)
    {
        bool _64 = q.next();
        if (_64)
        {
            uint _66 = uint(q.get_candidate_intersection_type()) - 1;
            if (_66 == 0u)
            {
                float2 _73 = q.get_candidate_triangle_barycentric_coord();
                float2 b = _73;
                int _75 = q.get_candidate_user_instance_id();
                uint inst = uint(_75);
                int _79 = q.get_candidate_primitive_id();
                int prim = _79;
                if (((b.x + float(inst)) + float(prim)) >= 0.0)
                {
                    q.commit_triangle_intersection();
                }
            }
            continue;
        }
        else
        {
            break;
        }
    }
    float t = -1.0;
    uint _95 = uint(q.get_committed_intersection_type());
    if (_95 == 1u)
    {
        float _99 = q.get_committed_distance();
        t = _99;
    }
    _103.hits[(p.y * 8u) + p.x] = t;
}

