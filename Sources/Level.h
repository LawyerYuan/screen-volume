#pragma once
#include <math.h>
#include <string.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <CoreAudio/CoreAudio.h>

// Packed and planar Float32 stereo. The callback never allocates or takes a lock.
typedef struct {
    _Atomic(float) target;
    _Atomic(unsigned) rendered, nonzero;
    _Atomic(bool) invalid;
    float last;
} GainState;

static inline int bounded(int v) { return v < 0 ? 0 : v > 100 ? 100 : v; }
static inline float gainFor(int v, bool muted) {
    float g = muted ? 0.f : bounded(v) / 100.f;
    return g * g;
}
static inline bool stereo(const AudioBufferList *a, size_t *frames) {
    if (!a || (a->mNumberBuffers != 1 && a->mNumberBuffers != 2)) return false;
    unsigned stride = 2 / a->mNumberBuffers;
    unsigned size = a->mBuffers[0].mDataByteSize;
    for (unsigned i=0; i<a->mNumberBuffers; i++) {
        const AudioBuffer *b = &a->mBuffers[i];
        if (!b->mData || b->mNumberChannels != stride || b->mDataByteSize != size) return false;
    }
    *frames = size / (stride * sizeof(float));
    return *frames > 0 && size % (stride * sizeof(float)) == 0;
}
static inline void applyLevel(GainState *s, const AudioBufferList *in, AudioBufferList *out) {
    size_t n=0, m=0;
    if (!stereo(in, &n) || !stereo(out, &m) || n != m) {
        if (out) for (unsigned i=0; i<out->mNumberBuffers; i++)
            if (out->mBuffers[i].mData) memset(out->mBuffers[i].mData, 0, out->mBuffers[i].mDataByteSize);
        atomic_store(&s->invalid, true);
        return;
    }
    const unsigned a=2/in->mNumberBuffers, b=2/out->mNumberBuffers;
    const float *l=in->mBuffers[0].mData, *r=(float*)in->mBuffers[2-a].mData+(a-1);
    float *ol=out->mBuffers[0].mData, *oright=(float*)out->mBuffers[2-b].mData+(b-1);
    const float target = atomic_load_explicit(&s->target, memory_order_relaxed);
    float g=s->last, step=(target-g)/(float)n;
    bool signal=false;
    for (size_t i=0; i<n; ++i) {
        g = (i+1 == n) ? target : g+step;
        float x=l[a*i], y=r[a*i];
        signal |= x!=0 || y!=0;
        ol[b*i] = x*g;
        oright[b*i] = y*g;
    }
    s->last=target;
    atomic_fetch_add_explicit(&s->rendered,1,memory_order_relaxed);
    if (signal) atomic_fetch_add_explicit(&s->nonzero,1,memory_order_relaxed);
}
