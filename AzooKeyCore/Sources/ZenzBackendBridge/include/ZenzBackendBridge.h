#ifndef ZENZ_BACKEND_BRIDGE_H
#define ZENZ_BACKEND_BRIDGE_H

#include "ZenzEngine.h"

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct kz_model kz_model;
typedef struct kz_context kz_context;

typedef struct {
    uint32_t size;
    const char *revision;
    kz_model *(*load_model)(const char *path, bool cpu_only);
    void (*free_model)(kz_model *);
    int32_t (*vocab_size)(const kz_model *);
    int32_t (*bos)(const kz_model *);
    int32_t (*eos)(const kz_model *);
    int32_t (*tokenize)(const kz_model *, const char *, int32_t, int32_t *, int32_t, bool add_bos);
    int32_t (*token_piece)(const kz_model *, int32_t, char *, int32_t);
    kz_context *(*create_context)(kz_model *, int32_t threads, bool recurrent_history, bool cpu_only);
    void (*free_context)(kz_context *);
    int32_t (*decode)(kz_context *, const int32_t *, int32_t count, int32_t position, int32_t sequence, int32_t logits_start);
    float *(*logits)(kz_context *);
    bool (*remove_sequence)(kz_context *, int32_t sequence, int32_t start, int32_t end);
    void (*copy_sequence)(kz_context *, int32_t source, int32_t target, int32_t start, int32_t end);
    int32_t (*sequence_position)(kz_context *, int32_t sequence);
    size_t (*state_size)(kz_context *, int32_t sequence);
    size_t (*read_state)(kz_context *, uint8_t *, size_t, int32_t sequence);
    size_t (*write_state)(kz_context *, const uint8_t *, size_t, int32_t sequence);
} kz_backend_api_v1;

const kz_backend_api_v1 *kz_backend_api(void);

#ifdef __cplusplus
}
#endif

#endif
