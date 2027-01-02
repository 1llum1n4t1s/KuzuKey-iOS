#include "ZenzEngine.h"

#include <dispatch/dispatch.h>
#include <fcntl.h>
#include <math.h>
#include <pthread.h>
#include <sched.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/sysctl.h>
#include <unistd.h>

#if defined(__aarch64__)
#include <arm_neon.h>
#define KZ_NEON 1
#else
#define KZ_NEON 0
#endif

enum {
    KZ_BLOCK = 32,
    KZ_BLOCK_BYTES = 34,
    KZ_BATCH = 32,
    KZ_MAX_THREADS = 8,
    KZ_REGIONS = 1024,
    KZ_ROW_CHUNK = 32,
    KZ_MAX_LAYERS = 48,
};

typedef struct {
    const uint8_t *data;
    int32_t rows;
    int32_t columns;
} kz_matrix;

typedef struct {
    float *attention_norm, *attention_norm_bias;
    float *ffn_norm, *ffn_norm_bias;
    float *qkv_bias, *projection_bias, *up_bias, *down_bias;
    kz_matrix qkv, projection, up, down;
} kz_layer;

typedef float (*kz_dot)(const uint8_t *row, const int8_t *input, const float *scales, int32_t blocks);

struct kz_engine {
    void *map;
    size_t map_size;
    int32_t width, heads, head_width, layer_count, vocabulary, positions;
    float epsilon;
    kz_matrix embedding, output;
    float *position_embedding;
    float *output_norm, *output_norm_bias;
    kz_layer layers[KZ_MAX_LAYERS];
    bool has_i8mm, has_dotprod;
    kz_dot dot;

    int32_t sequence_count, sequence_capacity, cell_capacity;
    int16_t *cells;
    int32_t *lengths;
    uint8_t *used;
    uint16_t *keys, *values;

    float *hidden, *normed, *wide, *attention;
    int8_t *quantized, *paired;
    float *scales, *paired_scales;
    float *logits;
    size_t logits_capacity;

    int32_t threads;
    pthread_t workers[KZ_MAX_THREADS];
    int32_t worker_count;
    dispatch_semaphore_t wake, done;
    atomic_bool stopping;
    atomic_int arrived, phase;
    atomic_int counters[KZ_REGIONS];

    const kz_input *batch;
    int32_t batch_count;
    int32_t batch_cells[KZ_BATCH];
    int32_t output_rows[KZ_BATCH];
    int32_t output_count;
    float *batch_logits;
};

typedef struct {
    kz_engine *engine;
    int32_t region;
} kz_worker;

static inline float half_to_float(uint16_t half) {
#if KZ_NEON
    __fp16 value;
    memcpy(&value, &half, sizeof(value));
    return value;
#else
    _Float16 value;
    memcpy(&value, &half, sizeof(value));
    return (float)value;
#endif
}

static inline uint16_t load_u16(const uint8_t *bytes) {
    uint16_t value;
    memcpy(&value, bytes, sizeof(value));
    return value;
}

static float dot_generic(const uint8_t *row, const int8_t *input, const float *scales, int32_t blocks) {
    float total = 0;
    for (int32_t block = 0; block < blocks; block++, row += KZ_BLOCK_BYTES, input += KZ_BLOCK) {
        const int8_t *weights = (const int8_t *)row + 2;
#if KZ_NEON
        int32x4_t sum = vdupq_n_s32(0);
        for (int32_t i = 0; i < KZ_BLOCK; i += 16) {
            int8x16_t a = vld1q_s8(weights + i), b = vld1q_s8(input + i);
            sum = vpadalq_s16(sum, vmull_s8(vget_low_s8(a), vget_low_s8(b)));
            sum = vpadalq_s16(sum, vmull_high_s8(a, b));
        }
        int32_t dot = vaddvq_s32(sum);
#else
        int32_t dot = 0;
        for (int32_t i = 0; i < KZ_BLOCK; i++) {
            dot += weights[i] * input[i];
        }
#endif
        total += (float)dot * half_to_float(load_u16(row)) * scales[block];
    }
    return total;
}

#if KZ_NEON
static bool has_feature(const char *name) {
    int value = 0;
    size_t size = sizeof(value);
    return sysctlbyname(name, &value, &size, NULL, 0) == 0 && value != 0;
}

__attribute__((target("dotprod")))
static float dot_dotprod(const uint8_t *row, const int8_t *input, const float *scales, int32_t blocks) {
    float32x4_t sums[4] = {vdupq_n_f32(0), vdupq_n_f32(0), vdupq_n_f32(0), vdupq_n_f32(0)};
    for (int32_t block = 0; block < blocks; block++, row += KZ_BLOCK_BYTES, input += KZ_BLOCK) {
        const int8_t *weights = (const int8_t *)row + 2;
        int32x4_t sum = vdotq_s32(vdupq_n_s32(0), vld1q_s8(weights), vld1q_s8(input));
        sum = vdotq_s32(sum, vld1q_s8(weights + 16), vld1q_s8(input + 16));
        sums[block & 3] = vfmaq_n_f32(sums[block & 3], vcvtq_f32_s32(sum), half_to_float(load_u16(row)) * scales[block]);
    }
    return vaddvq_f32(vaddq_f32(vaddq_f32(sums[0], sums[1]), vaddq_f32(sums[2], sums[3])));
}

__attribute__((target("dotprod")))
static void dot_four_inputs(const uint8_t *first, const uint8_t *second, size_t columns, const int8_t *inputs, const float *scales,
                            int32_t blocks, float results[2][4]) {
    const uint8_t *const rows[2] = {first, second};
    float32x4_t sums[2] = {vdupq_n_f32(0), vdupq_n_f32(0)};
    for (size_t block = 0; block < (size_t)blocks; block++) {
        int8x16_t low[4], high[4];
        for (size_t j = 0; j < 4; j++) {
            low[j] = vld1q_s8(inputs + j * columns + block * KZ_BLOCK);
            high[j] = vld1q_s8(inputs + j * columns + block * KZ_BLOCK + 16);
        }
        const float32x4_t scale = vld1q_f32(scales + block * 4);
        for (size_t i = 0; i < 2; i++) {
            const uint8_t *row = rows[i] + block * KZ_BLOCK_BYTES;
            const int8x16_t a = vld1q_s8((const int8_t *)row + 2), b = vld1q_s8((const int8_t *)row + 18);
            int32x4_t dots[4];
            for (size_t j = 0; j < 4; j++) {
                dots[j] = vdotq_s32(vdotq_s32(vdupq_n_s32(0), a, low[j]), b, high[j]);
            }
            const int32x4_t dot = vpaddq_s32(vpaddq_s32(dots[0], dots[1]), vpaddq_s32(dots[2], dots[3]));
            sums[i] = vfmaq_f32(sums[i], vcvtq_f32_s32(dot), vmulq_n_f32(scale, half_to_float(load_u16(row))));
        }
    }
    vst1q_f32(results[0], sums[0]);
    vst1q_f32(results[1], sums[1]);
}

static void pair_rows(const uint8_t *first, const uint8_t *second, int32_t blocks, int8_t *weights, float *scales) {
    for (int32_t block = 0; block < blocks; block++) {
        const uint8_t *a = first + block * KZ_BLOCK_BYTES, *b = second + block * KZ_BLOCK_BYTES;
        for (int32_t i = 0; i < KZ_BLOCK; i += 16) {
            int64x2_t x = vreinterpretq_s64_s8(vld1q_s8((const int8_t *)a + 2 + i));
            int64x2_t y = vreinterpretq_s64_s8(vld1q_s8((const int8_t *)b + 2 + i));
            vst1q_s8(weights, vreinterpretq_s8_s64(vzip1q_s64(x, y)));
            vst1q_s8(weights + 16, vreinterpretq_s8_s64(vzip2q_s64(x, y)));
            weights += 32;
        }
        float p = half_to_float(load_u16(a)), q = half_to_float(load_u16(b));
        scales[block * 4] = p;
        scales[block * 4 + 1] = p;
        scales[block * 4 + 2] = q;
        scales[block * 4 + 3] = q;
    }
}

__attribute__((target("i8mm"), always_inline))
static inline void multiply_pair_block(const int8_t *const *weights, int32_t row_pairs, const int8_t *const *inputs, int32_t input_pairs,
                                       const float *const *weight_scales, const float *const *input_scales, size_t block, float32x4_t sums[2][2]) {
    int32x4_t dots[2][2] = {{vdupq_n_s32(0), vdupq_n_s32(0)}, {vdupq_n_s32(0), vdupq_n_s32(0)}};
    for (size_t part = block * 64; part < block * 64 + 64; part += 16) {
        int8x16_t input[2];
        for (int32_t j = 0; j < input_pairs; j++) {
            input[j] = vld1q_s8(inputs[j] + part);
        }
        for (int32_t i = 0; i < row_pairs; i++) {
            const int8x16_t weight = vld1q_s8(weights[i] + part);
            for (int32_t j = 0; j < input_pairs; j++) {
                dots[i][j] = vmmlaq_s32(dots[i][j], weight, input[j]);
            }
        }
    }
    for (int32_t i = 0; i < row_pairs; i++) {
        const float32x4_t scale = vld1q_f32(weight_scales[i] + block * 4);
        for (int32_t j = 0; j < input_pairs; j++) {
            sums[i][j] = vfmaq_f32(sums[i][j], vcvtq_f32_s32(dots[i][j]), vmulq_f32(scale, vld1q_f32(input_scales[j] + block * 4)));
        }
    }
}

__attribute__((target("i8mm")))
static void multiply_pairs(const int8_t *weights, const float *weight_scales, const int8_t *inputs, const float *input_scales,
                           int32_t blocks, int32_t pairs, float *results) {
    const size_t stride = (size_t)blocks * KZ_BLOCK * 2, scale_stride = (size_t)blocks * 4;
    const int8_t *const weight_rows[2] = {weights, weights + stride};
    const float *const weight_scale_rows[2] = {weight_scales, weight_scales + scale_stride};
    for (int32_t pair = 0; pair < pairs; pair += 2) {
        const int8_t *const input_rows[2] = {inputs + pair * stride, inputs + (pair + 1) * stride};
        const float *const input_scale_rows[2] = {input_scales + pair * scale_stride, input_scales + (pair + 1) * scale_stride};
        float32x4_t sums[2][2] = {{vdupq_n_f32(0), vdupq_n_f32(0)}, {vdupq_n_f32(0), vdupq_n_f32(0)}};
        if (pair + 1 < pairs) {
            for (int32_t block = 0; block < blocks; block++) {
                multiply_pair_block(weight_rows, 2, input_rows, 2, weight_scale_rows, input_scale_rows, (size_t)block, sums);
            }
            vst1q_f32(results + pair * 8 + 8, sums[0][1]);
            vst1q_f32(results + pair * 8 + 12, sums[1][1]);
        } else {
            for (int32_t block = 0; block < blocks; block++) {
                multiply_pair_block(weight_rows, 2, input_rows, 1, weight_scale_rows, input_scale_rows, (size_t)block, sums);
            }
        }
        vst1q_f32(results + pair * 8, sums[0][0]);
        vst1q_f32(results + pair * 8 + 4, sums[1][0]);
    }
}

static inline float32x4_t exp_neon(float32x4_t x) {
    x = vmaxq_f32(vminq_f32(x, vdupq_n_f32(88)), vdupq_n_f32(-87));
    float32x4_t n = vrndnq_f32(vmulq_n_f32(x, 1.44269504088896341f));
    float32x4_t r = vfmsq_n_f32(vfmsq_n_f32(x, n, 0.693145751953125f), n, 1.42860682030941723e-6f);
    float32x4_t y = vfmaq_f32(vdupq_n_f32(8.3333337670e-3f), r, vdupq_n_f32(1.3888889225e-3f));
    y = vfmaq_f32(vdupq_n_f32(4.1666667908e-2f), r, y);
    y = vfmaq_f32(vdupq_n_f32(1.6666667163e-1f), r, y);
    y = vfmaq_f32(vdupq_n_f32(0.5f), r, y);
    y = vfmaq_f32(vdupq_n_f32(1), r, y);
    y = vfmaq_f32(vdupq_n_f32(1), r, y);
    int32x4_t exponent = vshlq_n_s32(vaddq_s32(vcvtq_s32_f32(n), vdupq_n_s32(127)), 23);
    return vmulq_f32(y, vreinterpretq_f32_s32(exponent));
}
#endif

static void quantize(const float *input, int32_t count, int8_t *output, float *scales) {
    for (int32_t start = 0; start < count; start += KZ_BLOCK) {
        float largest = 0;
#if KZ_NEON
        float32x4_t most = vdupq_n_f32(0);
        for (int32_t i = 0; i < KZ_BLOCK; i += 4) {
            most = vmaxq_f32(most, vabsq_f32(vld1q_f32(input + start + i)));
        }
        largest = vmaxvq_f32(most);
#else
        for (int32_t i = 0; i < KZ_BLOCK; i++) {
            largest = fmaxf(largest, fabsf(input[start + i]));
        }
#endif
        float scale = largest / 127, inverse = scale > 0 ? 1 / scale : 0;
        scales[start / KZ_BLOCK] = scale;
#if KZ_NEON
        for (int32_t i = 0; i < KZ_BLOCK; i += 16) {
            int16x4_t v[4];
            for (int32_t j = 0; j < 4; j++) {
                v[j] = vmovn_s32(vcvtnq_s32_f32(vmulq_n_f32(vld1q_f32(input + start + i + j * 4), inverse)));
            }
            vst1q_s8(output + start + i, vcombine_s8(vmovn_s16(vcombine_s16(v[0], v[1])), vmovn_s16(vcombine_s16(v[2], v[3]))));
        }
#else
        for (int32_t i = 0; i < KZ_BLOCK; i++) {
            output[start + i] = (int8_t)lrintf(input[start + i] * inverse);
        }
#endif
    }
}

static void pair_inputs(const int8_t *first, const int8_t *second, const float *first_scales, const float *second_scales,
                        int32_t blocks, int8_t *output, float *scales) {
    for (int32_t i = 0; i < blocks * KZ_BLOCK; i += 8) {
        memcpy(output + i * 2, first + i, 8);
        memcpy(output + i * 2 + 8, second + i, 8);
    }
    for (int32_t block = 0; block < blocks; block++) {
        scales[block * 4] = scales[block * 4 + 2] = first_scales[block];
        scales[block * 4 + 1] = scales[block * 4 + 3] = second_scales[block];
    }
}

static void gelu(float *values, int32_t count) {
    int32_t i = 0;
#if KZ_NEON
    for (; i + 4 <= count; i += 4) {
        float32x4_t x = vld1q_f32(values + i);
        float32x4_t inner = vmulq_f32(vmulq_n_f32(x, 2 * 0.79788456080286535f), vfmaq_n_f32(vdupq_n_f32(1), vmulq_f32(x, x), 0.044715f));
        float32x4_t gate = vdivq_f32(vdupq_n_f32(1), vaddq_f32(vdupq_n_f32(1), exp_neon(vnegq_f32(inner))));
        vst1q_f32(values + i, vmulq_f32(x, gate));
    }
#endif
    for (; i < count; i++) {
        float x = values[i];
        values[i] = x / (1 + expf(-2 * 0.79788456080286535f * x * (1 + 0.044715f * x * x)));
    }
}

static void normalize(const float *input, const float *weight, const float *bias, float *output, int32_t count, float epsilon) {
    float mean = 0, variance = 0;
#if KZ_NEON
    float32x4_t sum = vdupq_n_f32(0);
    for (int32_t i = 0; i < count; i += 4) {
        sum = vaddq_f32(sum, vld1q_f32(input + i));
    }
    mean = vaddvq_f32(sum) / (float)count;
    sum = vdupq_n_f32(0);
    for (int32_t i = 0; i < count; i += 4) {
        float32x4_t value = vsubq_f32(vld1q_f32(input + i), vdupq_n_f32(mean));
        sum = vfmaq_f32(sum, value, value);
    }
    variance = vaddvq_f32(sum) / (float)count;
#else
    for (int32_t i = 0; i < count; i++) {
        mean += input[i];
    }
    mean /= (float)count;
    for (int32_t i = 0; i < count; i++) {
        variance += (input[i] - mean) * (input[i] - mean);
    }
    variance /= (float)count;
#endif
    float scale = 1 / sqrtf(variance + epsilon);
    for (int32_t i = 0; i < count; i++) {
        output[i] = (input[i] - mean) * scale * weight[i] + bias[i];
    }
}

static inline void add(float *target, const float *value, int32_t count) {
    for (int32_t i = 0; i < count; i++) {
        target[i] += value[i];
    }
}

static void synchronize(kz_worker *worker) {
    kz_engine *engine = worker->engine;
    worker->region++;
    if (engine->threads == 1) {
        return;
    }
    int phase = atomic_load_explicit(&engine->phase, memory_order_relaxed);
    if (atomic_fetch_add_explicit(&engine->arrived, 1, memory_order_acq_rel) == engine->threads - 1) {
        atomic_store_explicit(&engine->arrived, 0, memory_order_relaxed);
        atomic_store_explicit(&engine->phase, phase + 1, memory_order_release);
        return;
    }
    for (int32_t spins = 0; atomic_load_explicit(&engine->phase, memory_order_acquire) == phase; spins++) {
        if (spins > 20000) {
            sched_yield();
        } else {
#if KZ_NEON
            __asm__ volatile("yield");
#endif
        }
    }
}

static inline int32_t next_chunk(kz_worker *worker) {
    return atomic_fetch_add_explicit(&worker->engine->counters[worker->region], 1, memory_order_relaxed);
}

static void multiply(kz_worker *worker, const kz_matrix *matrix, const float *bias, const float *input, int32_t count, float *output, int32_t stride) {
    kz_engine *engine = worker->engine;
    const int32_t columns = matrix->columns, rows = matrix->rows, blocks = columns / KZ_BLOCK;
    const size_t row_bytes = (size_t)blocks * KZ_BLOCK_BYTES;
    const bool is_paired = engine->has_i8mm && count > 1;
    const int32_t pairs = (count + 1) / 2;
    const int32_t grouped = engine->has_dotprod && !is_paired ? count / 4 * 4 : 0;
    for (int32_t pair; (pair = next_chunk(worker)) < pairs;) {
        int32_t first = pair * 2, second = first + 1 < count ? first + 1 : first;
        for (int32_t i = first; i <= second; i++) {
            float *scales = engine->scales + (size_t)i * blocks;
            quantize(input + (size_t)i * columns, columns, engine->quantized + (size_t)i * columns, scales);
            if (i < grouped) {
                float *group = engine->paired_scales + (size_t)(i / 4) * blocks * 4 + i % 4;
                for (int32_t block = 0; block < blocks; block++) {
                    group[block * 4] = scales[block];
                }
            }
        }
        if (is_paired) {
            pair_inputs(engine->quantized + (size_t)first * columns, engine->quantized + (size_t)second * columns,
                        engine->scales + (size_t)first * blocks, engine->scales + (size_t)second * blocks, blocks,
                        engine->paired + (size_t)pair * columns * 2, engine->paired_scales + (size_t)pair * blocks * 4);
        }
    }
    synchronize(worker);
    const int32_t chunks = (rows + KZ_ROW_CHUNK - 1) / KZ_ROW_CHUNK;
    for (int32_t chunk; (chunk = next_chunk(worker)) < chunks;) {
        int32_t row = chunk * KZ_ROW_CHUNK;
        const int32_t end = row + KZ_ROW_CHUNK < rows ? row + KZ_ROW_CHUNK : rows;
#if KZ_NEON
        if (is_paired) {
            int8_t weights[columns * 4];
            float scales[blocks * 8], results[pairs * 8];
            for (; row + 3 < end; row += 4) {
                const uint8_t *first = matrix->data + row * row_bytes;
                pair_rows(first, first + row_bytes, blocks, weights, scales);
                pair_rows(first + row_bytes * 2, first + row_bytes * 3, blocks, weights + columns * 2, scales + blocks * 4);
                multiply_pairs(weights, scales, engine->paired, engine->paired_scales, blocks, pairs, results);
                for (int32_t i = 0; i < count; i++) {
                    for (int32_t j = 0; j < 4; j++) {
                        output[(size_t)i * stride + row + j] = results[i / 2 * 8 + j * 2 + i % 2] + (bias ? bias[row + j] : 0);
                    }
                }
            }
        }
        for (; grouped > 0 && row + 1 < end; row += 2) {
            const uint8_t *first = matrix->data + row * row_bytes, *second = first + row_bytes;
            const float first_bias = bias ? bias[row] : 0, second_bias = bias ? bias[row + 1] : 0;
            for (int32_t i = 0; i < grouped; i += 4) {
                float results[2][4];
                dot_four_inputs(first, second, (size_t)columns, engine->quantized + (size_t)i * columns, engine->paired_scales + (size_t)i * blocks, blocks, results);
                for (int32_t j = 0; j < 4; j++) {
                    output[(size_t)(i + j) * stride + row] = results[0][j] + first_bias;
                    output[(size_t)(i + j) * stride + row + 1] = results[1][j] + second_bias;
                }
            }
            for (int32_t i = grouped; i < count; i++) {
                const int8_t *values = engine->quantized + (size_t)i * columns;
                const float *scales = engine->scales + (size_t)i * blocks;
                output[(size_t)i * stride + row] = engine->dot(first, values, scales, blocks) + first_bias;
                output[(size_t)i * stride + row + 1] = engine->dot(second, values, scales, blocks) + second_bias;
            }
        }
#endif
        for (; row < end; row++) {
            for (int32_t i = 0; i < count; i++) {
                output[(size_t)i * stride + row] = engine->dot(matrix->data + row * row_bytes, engine->quantized + (size_t)i * columns,
                                                               engine->scales + (size_t)i * blocks, blocks) + (bias ? bias[row] : 0);
            }
        }
    }
    synchronize(worker);
}

static void store_half(const float *input, uint16_t *output, int32_t count) {
#if KZ_NEON
    for (int32_t i = 0; i < count; i += 4) {
        vst1_u16(output + i, vreinterpret_u16_f16(vcvt_f16_f32(vld1q_f32(input + i))));
    }
#else
    for (int32_t i = 0; i < count; i++) {
        _Float16 value = (_Float16)input[i];
        memcpy(output + i, &value, sizeof(value));
    }
#endif
}

static float dot_half(const float *a, const uint16_t *b, int32_t count) {
#if KZ_NEON
    float32x4_t p = vdupq_n_f32(0), q = vdupq_n_f32(0);
    for (int32_t i = 0; i < count; i += 8) {
        float16x8_t half = vreinterpretq_f16_u16(vld1q_u16(b + i));
        p = vfmaq_f32(p, vld1q_f32(a + i), vcvt_f32_f16(vget_low_f16(half)));
        q = vfmaq_f32(q, vld1q_f32(a + i + 4), vcvt_high_f32_f16(half));
    }
    return vaddvq_f32(vaddq_f32(p, q));
#else
    float sum = 0;
    for (int32_t i = 0; i < count; i++) {
        sum += a[i] * half_to_float(b[i]);
    }
    return sum;
#endif
}

static void add_scaled_half(float *target, const uint16_t *value, float scale, int32_t count) {
#if KZ_NEON
    for (int32_t i = 0; i < count; i += 8) {
        float16x8_t half = vreinterpretq_f16_u16(vld1q_u16(value + i));
        vst1q_f32(target + i, vfmaq_n_f32(vld1q_f32(target + i), vcvt_f32_f16(vget_low_f16(half)), scale));
        vst1q_f32(target + i + 4, vfmaq_n_f32(vld1q_f32(target + i + 4), vcvt_high_f32_f16(half), scale));
    }
#else
    for (int32_t i = 0; i < count; i++) {
        target[i] += half_to_float(value[i]) * scale;
    }
#endif
}

static void softmax(float *values, int32_t count) {
    float largest = values[0], sum = 0;
    for (int32_t i = 1; i < count; i++) {
        largest = fmaxf(largest, values[i]);
    }
    int32_t i = 0;
#if KZ_NEON
    float32x4_t total = vdupq_n_f32(0);
    for (; i + 4 <= count; i += 4) {
        float32x4_t value = exp_neon(vsubq_f32(vld1q_f32(values + i), vdupq_n_f32(largest)));
        vst1q_f32(values + i, value);
        total = vaddq_f32(total, value);
    }
    sum = vaddvq_f32(total);
#endif
    for (; i < count; i++) {
        values[i] = expf(values[i] - largest);
        sum += values[i];
    }
    for (i = 0; i < count; i++) {
        values[i] /= sum;
    }
}

static void attend(kz_engine *engine, int32_t layer, int32_t index, const float *query, float *output) {
    const kz_input *input = &engine->batch[index];
    const int16_t *cells = engine->cells + (size_t)input->sequence * engine->sequence_capacity;
    const int32_t count = input->position + 1, width = engine->width, head_width = engine->head_width;
    const uint16_t *keys = engine->keys + (size_t)layer * engine->cell_capacity * width;
    const uint16_t *values = engine->values + (size_t)layer * engine->cell_capacity * width;
    const float scale = 1 / sqrtf((float)head_width);
    float weights[count];
    memset(output, 0, sizeof(float) * (size_t)width);
    for (int32_t head = 0; head < engine->heads; head++) {
        const int32_t offset = head * head_width;
        for (int32_t i = 0; i < count; i++) {
            weights[i] = dot_half(query + offset, keys + (size_t)cells[i] * width + offset, head_width) * scale;
        }
        softmax(weights, count);
        for (int32_t i = 0; i < count; i++) {
            add_scaled_half(output + offset, values + (size_t)cells[i] * width + offset, weights[i], head_width);
        }
    }
}

static void embed(kz_engine *engine, int32_t index) {
    const int32_t width = engine->width;
    const kz_input *input = &engine->batch[index];
    const uint8_t *row = engine->embedding.data + (size_t)input->token * (size_t)(width / KZ_BLOCK * KZ_BLOCK_BYTES);
    const float *position = engine->position_embedding + (size_t)input->position * width;
    float *output = engine->hidden + (size_t)index * width;
    for (int32_t i = 0; i < width; i += KZ_BLOCK, row += KZ_BLOCK_BYTES) {
        float scale = half_to_float(load_u16(row));
        for (int32_t j = 0; j < KZ_BLOCK; j++) {
            output[i + j] = (float)((const int8_t *)row)[2 + j] * scale + position[i + j];
        }
    }
}

static void run_batch(kz_worker *worker) {
    kz_engine *engine = worker->engine;
    const int32_t count = engine->batch_count, width = engine->width;
    for (int32_t i; (i = next_chunk(worker)) < count;) {
        embed(engine, i);
    }
    synchronize(worker);
    for (int32_t index = 0; index < engine->layer_count; index++) {
        const kz_layer *layer = &engine->layers[index];
        uint16_t *keys = engine->keys + (size_t)index * engine->cell_capacity * width;
        uint16_t *values = engine->values + (size_t)index * engine->cell_capacity * width;
        for (int32_t i; (i = next_chunk(worker)) < count;) {
            normalize(engine->hidden + (size_t)i * width, layer->attention_norm, layer->attention_norm_bias, engine->normed + (size_t)i * width, width, engine->epsilon);
        }
        synchronize(worker);
        multiply(worker, &layer->qkv, layer->qkv_bias, engine->normed, count, engine->wide, width * 3);
        for (int32_t i; (i = next_chunk(worker)) < count;) {
            const float *qkv = engine->wide + (size_t)i * width * 3;
            store_half(qkv + width, keys + (size_t)engine->batch_cells[i] * width, width);
            store_half(qkv + width * 2, values + (size_t)engine->batch_cells[i] * width, width);
        }
        synchronize(worker);
        for (int32_t i; (i = next_chunk(worker)) < count;) {
            attend(engine, index, i, engine->wide + (size_t)i * width * 3, engine->attention + (size_t)i * width);
        }
        synchronize(worker);
        multiply(worker, &layer->projection, layer->projection_bias, engine->attention, count, engine->normed, width);
        for (int32_t i; (i = next_chunk(worker)) < count;) {
            add(engine->hidden + (size_t)i * width, engine->normed + (size_t)i * width, width);
            normalize(engine->hidden + (size_t)i * width, layer->ffn_norm, layer->ffn_norm_bias, engine->normed + (size_t)i * width, width, engine->epsilon);
        }
        synchronize(worker);
        multiply(worker, &layer->up, layer->up_bias, engine->normed, count, engine->wide, width * 4);
        for (int32_t i; (i = next_chunk(worker)) < count * 4;) {
            gelu(engine->wide + (size_t)i * width, width);
        }
        synchronize(worker);
        multiply(worker, &layer->down, layer->down_bias, engine->wide, count, engine->normed, width);
        for (int32_t i; (i = next_chunk(worker)) < count;) {
            add(engine->hidden + (size_t)i * width, engine->normed + (size_t)i * width, width);
        }
        synchronize(worker);
    }
    if (engine->output_count == 0) {
        return;
    }
    for (int32_t i; (i = next_chunk(worker)) < engine->output_count;) {
        normalize(engine->hidden + (size_t)engine->output_rows[i] * width, engine->output_norm, engine->output_norm_bias, engine->normed + (size_t)i * width, width, engine->epsilon);
    }
    synchronize(worker);
    multiply(worker, &engine->output, NULL, engine->normed, engine->output_count, engine->batch_logits, engine->vocabulary);
}

static void *work(void *argument) {
    kz_engine *engine = argument;
    while (true) {
        dispatch_semaphore_wait(engine->wake, DISPATCH_TIME_FOREVER);
        if (atomic_load(&engine->stopping)) {
            return NULL;
        }
        kz_worker worker = {.engine = engine};
        run_batch(&worker);
        dispatch_semaphore_signal(engine->done);
    }
}

static int32_t allocate_cell(kz_engine *engine) {
    for (int32_t cell = 0; cell < engine->cell_capacity; cell++) {
        if (!engine->used[cell]) {
            engine->used[cell] = 1;
            return cell;
        }
    }
    return -1;
}

static void mark_used_cells(kz_engine *engine) {
    memset(engine->used, 0, (size_t)engine->cell_capacity);
    for (int32_t sequence = 0; sequence < engine->sequence_count; sequence++) {
        const int16_t *cells = engine->cells + (size_t)sequence * engine->sequence_capacity;
        for (int32_t i = 0; i < engine->lengths[sequence]; i++) {
            engine->used[cells[i]] = 1;
        }
    }
}

const float *kz_engine_decode(kz_engine *engine, const kz_input *inputs, int32_t count) {
    size_t outputs = 0;
    for (int32_t i = 0; i < count; i++) {
        if (inputs[i].token < 0 || inputs[i].token >= engine->vocabulary || inputs[i].sequence < 0 || inputs[i].sequence >= engine->sequence_count
            || inputs[i].position < 0 || inputs[i].position >= engine->sequence_capacity) {
            return NULL;
        }
        outputs += inputs[i].is_output;
    }
    if (count <= 0 || outputs == 0) {
        return NULL;
    }
    if (outputs > engine->logits_capacity) {
        float *logits = realloc(engine->logits, sizeof(float) * outputs * (size_t)engine->vocabulary);
        if (!logits) {
            return NULL;
        }
        engine->logits = logits;
        engine->logits_capacity = outputs;
    }
    mark_used_cells(engine);
    float *logits = engine->logits;
    for (int32_t start = 0; start < count; start += KZ_BATCH) {
        engine->batch = inputs + start;
        engine->batch_count = count - start < KZ_BATCH ? count - start : KZ_BATCH;
        engine->batch_logits = logits;
        engine->output_count = 0;
        for (int32_t i = 0; i < engine->batch_count; i++) {
            const kz_input *input = &engine->batch[i];
            int32_t cell = input->position == engine->lengths[input->sequence] ? allocate_cell(engine) : -1;
            if (cell < 0) {
                return NULL;
            }
            engine->cells[(size_t)input->sequence * engine->sequence_capacity + input->position] = (int16_t)cell;
            engine->lengths[input->sequence]++;
            engine->batch_cells[i] = cell;
            if (input->is_output) {
                engine->output_rows[engine->output_count++] = i;
            }
        }
        for (int32_t i = 0; i < KZ_REGIONS; i++) {
            atomic_store_explicit(&engine->counters[i], 0, memory_order_relaxed);
        }
        for (int32_t i = 0; i < engine->worker_count; i++) {
            dispatch_semaphore_signal(engine->wake);
        }
        kz_worker worker = {.engine = engine};
        run_batch(&worker);
        for (int32_t i = 0; i < engine->worker_count; i++) {
            dispatch_semaphore_wait(engine->done, DISPATCH_TIME_FOREVER);
        }
        logits += (size_t)engine->output_count * engine->vocabulary;
    }
    return engine->logits;
}

void kz_engine_remove(kz_engine *engine, int32_t sequence, int32_t start) {
    if (sequence >= 0 && sequence < engine->sequence_count && start >= 0 && start < engine->lengths[sequence]) {
        engine->lengths[sequence] = start;
    }
}

void kz_engine_copy(kz_engine *engine, int32_t source, int32_t target, int32_t length) {
    if (source < 0 || target < 0 || source >= engine->sequence_count || target >= engine->sequence_count || source == target) {
        return;
    }
    if (length > engine->lengths[source]) {
        length = engine->lengths[source];
    }
    if (length < 0) {
        length = 0;
    }
    memcpy(engine->cells + (size_t)target * engine->sequence_capacity, engine->cells + (size_t)source * engine->sequence_capacity, sizeof(int16_t) * (size_t)length);
    engine->lengths[target] = length;
}

int32_t kz_engine_vocabulary_size(const kz_engine *engine) {
    return engine->vocabulary;
}

typedef struct {
    const uint8_t *bytes;
    size_t size, offset;
    bool failed;
} kz_reader;

typedef struct {
    const char *name;
    size_t name_length;
    uint32_t type;
    uint64_t dimensions[4];
    uint64_t offset;
} kz_tensor;

static uint64_t read_integer(kz_reader *reader, size_t size) {
    uint64_t value = 0;
    if (reader->failed || size > 8 || reader->size - reader->offset < size) {
        reader->failed = true;
        return 0;
    }
    memcpy(&value, reader->bytes + reader->offset, size);
    reader->offset += size;
    return value;
}

static void skip(kz_reader *reader, uint64_t size) {
    if (reader->failed || reader->size - reader->offset < size) {
        reader->failed = true;
        return;
    }
    reader->offset += size;
}

static const char *read_string(kz_reader *reader, size_t *length) {
    *length = read_integer(reader, 8);
    const char *text = (const char *)reader->bytes + reader->offset;
    skip(reader, *length);
    return text;
}

static size_t scalar_size(uint32_t type) {
    static const size_t sizes[] = {1, 1, 2, 2, 4, 4, 4, 1, 0, 0, 8, 8, 8};
    return type < sizeof(sizes) / sizeof(sizes[0]) ? sizes[type] : 0;
}

static uint64_t read_value(kz_reader *reader, uint32_t type) {
    size_t length;
    if (type == 8) {
        read_string(reader, &length);
        return 0;
    }
    if (type == 9) {
        uint32_t item = (uint32_t)read_integer(reader, 4);
        uint64_t count = read_integer(reader, 8);
        if (item == 8) {
            for (uint64_t i = 0; i < count && !reader->failed; i++) {
                read_string(reader, &length);
            }
        } else if (scalar_size(item) == 0 || count > reader->size) {
            reader->failed = true;
        } else {
            skip(reader, count * scalar_size(item));
        }
        return 0;
    }
    if (scalar_size(type) == 0) {
        reader->failed = true;
        return 0;
    }
    return read_integer(reader, scalar_size(type));
}

static bool matches(const char *name, size_t length, const char *expected) {
    return strlen(expected) == length && memcmp(name, expected, length) == 0;
}

static const kz_tensor *find_tensor(const kz_tensor *tensors, uint64_t count, const char *name) {
    for (uint64_t i = 0; i < count; i++) {
        if (matches(tensors[i].name, tensors[i].name_length, name)) {
            return &tensors[i];
        }
    }
    return NULL;
}

typedef struct {
    const kz_tensor *tensors;
    uint64_t count;
    const uint8_t *data;
    size_t size;
    bool failed;
} kz_file;

static kz_matrix load_matrix(kz_file *file, const char *name, int32_t columns, int32_t rows) {
    const kz_tensor *tensor = find_tensor(file->tensors, file->count, name);
    size_t size = (size_t)rows * (size_t)(columns / KZ_BLOCK) * KZ_BLOCK_BYTES;
    if (!tensor || tensor->type != 8 || tensor->dimensions[0] != (uint64_t)columns || tensor->dimensions[1] != (uint64_t)rows
        || tensor->offset > file->size || file->size - tensor->offset < size) {
        file->failed = true;
        return (kz_matrix){0};
    }
    return (kz_matrix){file->data + tensor->offset, rows, columns};
}

static float *load_floats(kz_file *file, const char *name, size_t count) {
    const kz_tensor *tensor = find_tensor(file->tensors, file->count, name);
    size_t item = tensor && tensor->type == 1 ? 2 : 4;
    if (!tensor || tensor->type > 1 || tensor->dimensions[0] * tensor->dimensions[1] != count
        || tensor->offset > file->size || file->size - tensor->offset < count * item) {
        file->failed = true;
        return NULL;
    }
    float *values = malloc(sizeof(float) * count);
    if (!values) {
        file->failed = true;
        return NULL;
    }
    const uint8_t *data = file->data + tensor->offset;
    if (item == 4) {
        memcpy(values, data, sizeof(float) * count);
    } else {
        for (size_t i = 0; i < count; i++) {
            values[i] = half_to_float(load_u16(data + i * 2));
        }
    }
    return values;
}

static bool load_file(kz_engine *engine) {
    kz_reader reader = {.bytes = engine->map, .size = engine->map_size};
    if (read_integer(&reader, 4) != 0x46554747 || read_integer(&reader, 4) != 3) {
        return false;
    }
    uint64_t tensor_count = read_integer(&reader, 8), value_count = read_integer(&reader, 8), alignment = 32;
    engine->epsilon = 1e-5f;
    for (uint64_t i = 0; i < value_count && !reader.failed; i++) {
        size_t length;
        const char *key = read_string(&reader, &length);
        uint64_t value = read_value(&reader, (uint32_t)read_integer(&reader, 4));
        if (matches(key, length, "gpt2.embedding_length")) {
            engine->width = (int32_t)value;
        } else if (matches(key, length, "gpt2.attention.head_count")) {
            engine->heads = (int32_t)value;
        } else if (matches(key, length, "gpt2.block_count")) {
            engine->layer_count = (int32_t)value;
        } else if (matches(key, length, "gpt2.context_length")) {
            engine->positions = (int32_t)value;
        } else if (matches(key, length, "gpt2.attention.layer_norm_epsilon")) {
            uint32_t bits = (uint32_t)value;
            memcpy(&engine->epsilon, &bits, sizeof(bits));
        } else if (matches(key, length, "general.alignment")) {
            alignment = value;
        }
    }
    const int32_t width = engine->width;
    if (reader.failed || tensor_count > 4096 || alignment == 0 || width <= 0 || width % KZ_BLOCK != 0 || width > 4096 || engine->heads <= 0
        || width % engine->heads != 0 || (width / engine->heads) % 8 != 0 || engine->layer_count <= 0 || engine->layer_count > KZ_MAX_LAYERS
        || engine->positions < engine->sequence_capacity || engine->positions > 65536) {
        return false;
    }
    engine->head_width = width / engine->heads;
    kz_tensor *tensors = calloc(tensor_count, sizeof(kz_tensor));
    if (!tensors) {
        return false;
    }
    for (uint64_t i = 0; i < tensor_count; i++) {
        tensors[i].name = read_string(&reader, &tensors[i].name_length);
        uint32_t dimensions = (uint32_t)read_integer(&reader, 4);
        reader.failed = reader.failed || dimensions > 4;
        for (uint32_t j = 0; j < 4; j++) {
            tensors[i].dimensions[j] = j < dimensions && !reader.failed ? read_integer(&reader, 8) : 1;
        }
        tensors[i].type = (uint32_t)read_integer(&reader, 4);
        tensors[i].offset = read_integer(&reader, 8);
    }
    size_t start = (reader.offset + alignment - 1) / alignment * alignment;
    if (reader.failed || start > engine->map_size) {
        free(tensors);
        return false;
    }
    kz_file file = {.tensors = tensors, .count = tensor_count, .data = (const uint8_t *)engine->map + start, .size = engine->map_size - start};
    const kz_tensor *embedding = find_tensor(tensors, tensor_count, "token_embd.weight");
    engine->vocabulary = embedding && embedding->dimensions[1] < 1000000 ? (int32_t)embedding->dimensions[1] : 0;
    engine->embedding = load_matrix(&file, "token_embd.weight", width, engine->vocabulary);
    engine->output = load_matrix(&file, "output.weight", width, engine->vocabulary);
    engine->position_embedding = load_floats(&file, "position_embd.weight", (size_t)engine->positions * width);
    engine->output_norm = load_floats(&file, "output_norm.weight", width);
    engine->output_norm_bias = load_floats(&file, "output_norm.bias", width);
    for (int32_t i = 0; i < engine->layer_count; i++) {
        kz_layer *layer = &engine->layers[i];
        const struct {
            const char *name;
            kz_matrix *matrix;
            float **values;
            int32_t columns, rows;
        } parts[] = {
            {"attn_norm.weight", NULL, &layer->attention_norm, width, 1},
            {"attn_norm.bias", NULL, &layer->attention_norm_bias, width, 1},
            {"ffn_norm.weight", NULL, &layer->ffn_norm, width, 1},
            {"ffn_norm.bias", NULL, &layer->ffn_norm_bias, width, 1},
            {"attn_qkv.weight", &layer->qkv, NULL, width, width * 3},
            {"attn_qkv.bias", NULL, &layer->qkv_bias, width * 3, 1},
            {"attn_output.weight", &layer->projection, NULL, width, width},
            {"attn_output.bias", NULL, &layer->projection_bias, width, 1},
            {"ffn_up.weight", &layer->up, NULL, width, width * 4},
            {"ffn_up.bias", NULL, &layer->up_bias, width * 4, 1},
            {"ffn_down.weight", &layer->down, NULL, width * 4, width},
            {"ffn_down.bias", NULL, &layer->down_bias, width, 1},
        };
        for (size_t j = 0; j < sizeof(parts) / sizeof(parts[0]); j++) {
            char name[64];
            snprintf(name, sizeof(name), "blk.%d.%s", i, parts[j].name);
            if (parts[j].matrix) {
                *parts[j].matrix = load_matrix(&file, name, parts[j].columns, parts[j].rows);
            } else {
                *parts[j].values = load_floats(&file, name, (size_t)parts[j].columns);
            }
        }
    }
    free(tensors);
    return !file.failed;
}

static bool allocate(kz_engine *engine) {
    const size_t width = (size_t)engine->width, widest = width * 4, batch = KZ_BATCH;
    const size_t cache = (size_t)engine->layer_count * (size_t)engine->cell_capacity * width;
    engine->cells = calloc((size_t)engine->sequence_count * (size_t)engine->sequence_capacity, sizeof(int16_t));
    engine->lengths = calloc((size_t)engine->sequence_count, sizeof(int32_t));
    engine->used = calloc((size_t)engine->cell_capacity, 1);
    engine->keys = calloc(cache, sizeof(uint16_t));
    engine->values = calloc(cache, sizeof(uint16_t));
    engine->hidden = calloc(batch * width, sizeof(float));
    engine->normed = calloc(batch * width, sizeof(float));
    engine->attention = calloc(batch * width, sizeof(float));
    engine->wide = calloc(batch * widest, sizeof(float));
    engine->quantized = calloc(batch, widest);
    engine->paired = calloc(batch, widest);
    engine->scales = calloc(batch * widest / KZ_BLOCK, sizeof(float));
    engine->paired_scales = calloc(batch * widest / KZ_BLOCK * 2, sizeof(float));
    return engine->cells && engine->lengths && engine->used && engine->keys && engine->values && engine->hidden && engine->normed
        && engine->attention && engine->wide && engine->quantized && engine->paired && engine->scales && engine->paired_scales;
}

kz_engine *kz_engine_create(const char *path, int32_t threads, int32_t sequence_count, int32_t sequence_capacity, int32_t cell_capacity) {
    if (sequence_count <= 0 || sequence_capacity <= 0 || cell_capacity <= 0 || cell_capacity > INT16_MAX) {
        return NULL;
    }
    kz_engine *engine = calloc(1, sizeof(kz_engine));
    if (!engine) {
        return NULL;
    }
    engine->sequence_count = sequence_count;
    engine->sequence_capacity = sequence_capacity;
    engine->cell_capacity = cell_capacity;
    engine->threads = threads < 1 ? 1 : threads > KZ_MAX_THREADS ? KZ_MAX_THREADS : threads;
    engine->dot = dot_generic;
#if KZ_NEON
    engine->has_dotprod = has_feature("hw.optional.arm.FEAT_DotProd");
    if (engine->has_dotprod) {
        engine->dot = dot_dotprod;
    }
    engine->has_i8mm = has_feature("hw.optional.arm.FEAT_I8MM");
#endif
    int file = open(path, O_RDONLY);
    struct stat status;
    if (file >= 0 && fstat(file, &status) == 0 && status.st_size > 0) {
        void *map = mmap(NULL, (size_t)status.st_size, PROT_READ, MAP_PRIVATE, file, 0);
        if (map != MAP_FAILED) {
            engine->map = map;
            engine->map_size = (size_t)status.st_size;
        }
    }
    if (file >= 0) {
        close(file);
    }
    if (!engine->map || !load_file(engine) || !allocate(engine)) {
        kz_engine_free(engine);
        return NULL;
    }
    if (engine->threads > 1) {
        engine->wake = dispatch_semaphore_create(0);
        engine->done = dispatch_semaphore_create(0);
        pthread_attr_t attributes;
        pthread_attr_init(&attributes);
        pthread_attr_set_qos_class_np(&attributes, QOS_CLASS_USER_INITIATED, 0);
        for (int32_t i = 0; i < engine->threads - 1; i++) {
            if (pthread_create(&engine->workers[engine->worker_count], &attributes, work, engine) == 0) {
                engine->worker_count++;
            }
        }
        pthread_attr_destroy(&attributes);
        engine->threads = engine->worker_count + 1;
    }
    return engine;
}

void kz_engine_free(kz_engine *engine) {
    if (!engine) {
        return;
    }
    atomic_store(&engine->stopping, true);
    for (int32_t i = 0; i < engine->worker_count; i++) {
        dispatch_semaphore_signal(engine->wake);
    }
    for (int32_t i = 0; i < engine->worker_count; i++) {
        pthread_join(engine->workers[i], NULL);
    }
#if !__has_feature(objc_arc)
    if (engine->wake) {
        dispatch_release(engine->wake);
    }
    if (engine->done) {
        dispatch_release(engine->done);
    }
#endif
    for (int32_t i = 0; i < KZ_MAX_LAYERS; i++) {
        kz_layer *layer = &engine->layers[i];
        free(layer->attention_norm);
        free(layer->attention_norm_bias);
        free(layer->ffn_norm);
        free(layer->ffn_norm_bias);
        free(layer->qkv_bias);
        free(layer->projection_bias);
        free(layer->up_bias);
        free(layer->down_bias);
    }
    free(engine->position_embedding);
    free(engine->output_norm);
    free(engine->output_norm_bias);
    free(engine->cells);
    free(engine->lengths);
    free(engine->used);
    free(engine->keys);
    free(engine->values);
    free(engine->hidden);
    free(engine->normed);
    free(engine->attention);
    free(engine->wide);
    free(engine->quantized);
    free(engine->paired);
    free(engine->scales);
    free(engine->paired_scales);
    free(engine->logits);
    if (engine->map) {
        munmap(engine->map, engine->map_size);
    }
    free(engine);
}
