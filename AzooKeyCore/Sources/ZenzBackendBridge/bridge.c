#include "ZenzBackendBridge.h"

#include <dlfcn.h>
#include <string.h>

const kz_backend_api_v1 *kz_backend_api(void) {
    typedef const kz_backend_api_v1 *(*entry_point)(void);
    entry_point entry = (entry_point)dlsym(RTLD_DEFAULT, "azk_neural_backend_v1");
    if (!entry) {
        return NULL;
    }
    const kz_backend_api_v1 *api = entry();
    if (!api || api->size != sizeof(kz_backend_api_v1) || !api->revision || strcmp(api->revision, "b4846") != 0) {
        return NULL;
    }
    return api;
}
