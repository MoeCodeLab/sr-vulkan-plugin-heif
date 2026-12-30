/* Run with example.heic and optionally the absolute path to the plugin. */
#include "sr_vulkan_c.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CHECK(expr) do { if (!(expr)) { \
    fprintf(stderr, "Failed at line %d: %s\n", __LINE__, #expr); return 1; \
} } while (0)

int main(int argc, char** argv)
{
    CHECK(argc == 2 || argc == 3);
    CHECK(sr_c_get_features() & SR_FEATURE_HEIF_PLUGIN);
    if (argc == 3)
        CHECK(sr_c_register_heif_library(argv[2]) == SR_OK);
    CHECK(sr_c_has_heif_plugin());
    char version[80] = {0};
    CHECK(sr_c_get_heif_version(version, sizeof(version)) > 0);
    FILE* file = fopen(argv[1], "rb");
    CHECK(file && fseek(file, 0, SEEK_END) == 0);
    long size = ftell(file);
    CHECK(size > 0);
    rewind(file);
    uint8_t* bytes = (uint8_t*)malloc((size_t)size);
    CHECK(bytes && fread(bytes, 1, (size_t)size, file) == (size_t)size);
    fclose(file);

    sr_probe_result_t probe;
    CHECK(sr_c_probe(bytes, (size_t)size, -1, &probe) == SR_OK);
    CHECK(probe.width > 0 && probe.height > 0 && strcmp(probe.format, "heic") == 0);
    sr_decode_raw_result_t raw;
    CHECK(sr_c_decode_raw(bytes, (size_t)size, 128, 0, 0, -1, "rgba", 8, &raw) == SR_OK);
    CHECK(raw.data && raw.width > 0 && raw.height > 0 && raw.width <= 128 && raw.height <= 128);
    CHECK(raw.data_size == (size_t)raw.width * raw.height * 4);
    printf("libheif %s: HEIC %dx%d -> RGBA %dx%d, features=0x%x\n",
           version, probe.width, probe.height, raw.width, raw.height, sr_c_get_features());
    sr_c_decode_raw_result_free(&raw);
    sr_c_probe_result_free(&probe);
    free(bytes);
    return 0;
}
