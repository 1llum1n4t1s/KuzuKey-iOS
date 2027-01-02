#ifndef ZENZ_ENGINE_H
#define ZENZ_ENGINE_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct kz_engine kz_engine;

typedef struct {
    int32_t token;
    int32_t position;
    int32_t sequence;
    bool is_output;
} kz_input;

kz_engine *kz_engine_create(const char *path, int32_t threads, int32_t sequence_count, int32_t sequence_capacity, int32_t cell_capacity);
void kz_engine_free(kz_engine *engine);
int32_t kz_engine_vocabulary_size(const kz_engine *engine);
const float *kz_engine_decode(kz_engine *engine, const kz_input *inputs, int32_t count);
void kz_engine_remove(kz_engine *engine, int32_t sequence, int32_t start);
void kz_engine_copy(kz_engine *engine, int32_t source, int32_t target, int32_t length);

#ifdef __cplusplus
}
#endif

#endif
