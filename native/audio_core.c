// Minimal native audio core for the LPLS audio slicer.
// Uses the miniaudio static library built by the minisound_ffi plugin.
// Decodes WAV/MP3 to mono signed 16-bit PCM and writes WAV slices.

#include "miniaudio.h"

#include <stdint.h>
#include <stdlib.h>

#if defined(_WIN32)
#include <windows.h>
#define LPLS_EXPORT __declspec(dllexport)
#else
#define LPLS_EXPORT __attribute__((visibility("default")))
#endif

typedef struct {
    ma_decoder decoder;
    ma_uint32 sample_rate;
} lpls_decoder_handle;

// Dart passes UTF-8 paths. On Windows miniaudio's narrow fopen() uses the
// system ANSI codepage, so convert to UTF-16 and use the _w variants.
#if defined(_WIN32)
static wchar_t* utf8_to_wide(const char* text) {
    int length = MultiByteToWideChar(CP_UTF8, 0, text, -1, NULL, 0);
    wchar_t* wide;
    if (length <= 0) return NULL;
    wide = (wchar_t*)malloc((size_t)length * sizeof(wchar_t));
    if (wide == NULL) return NULL;
    if (MultiByteToWideChar(CP_UTF8, 0, text, -1, wide, length) <= 0) {
        free(wide);
        return NULL;
    }
    return wide;
}
#endif

static ma_result open_decoder(
    const char* path,
    const ma_decoder_config* config,
    ma_decoder* decoder
) {
#if defined(_WIN32)
    wchar_t* wide = utf8_to_wide(path);
    ma_result result;
    if (wide == NULL) return MA_OUT_OF_MEMORY;
    result = ma_decoder_init_file_w(wide, config, decoder);
    free(wide);
    return result;
#else
    return ma_decoder_init_file(path, config, decoder);
#endif
}

static ma_result init_encoder(
    const char* path,
    const ma_encoder_config* config,
    ma_encoder* encoder
) {
#if defined(_WIN32)
    wchar_t* wide = utf8_to_wide(path);
    ma_result result;
    if (wide == NULL) return MA_OUT_OF_MEMORY;
    result = ma_encoder_init_file_w(wide, config, encoder);
    free(wide);
    return result;
#else
    return ma_encoder_init_file(path, config, encoder);
#endif
}

LPLS_EXPORT void* lpls_audio_open(
    const char* path,
    uint64_t* out_frames,
    uint32_t* out_sample_rate,
    int32_t* out_error
) {
    lpls_decoder_handle* handle = NULL;
    ma_result result;

    if (out_error != NULL) *out_error = MA_INVALID_ARGS;
    if (path == NULL || out_frames == NULL || out_sample_rate == NULL) return NULL;

    handle = (lpls_decoder_handle*)malloc(sizeof(*handle));
    if (handle == NULL) {
        if (out_error != NULL) *out_error = MA_OUT_OF_MEMORY;
        return NULL;
    }

    // Mono s16 at native sample rate: miniaudio handles channel conversion,
    // MP3/WAV decoding and resampling-free output.
    ma_decoder_config config = ma_decoder_config_init(ma_format_s16, 1, 0);
    result = open_decoder(path, &config, &handle->decoder);
    if (result != MA_SUCCESS) {
        free(handle);
        if (out_error != NULL) *out_error = (int32_t)result;
        return NULL;
    }

    handle->sample_rate = handle->decoder.outputSampleRate;
    result = ma_decoder_get_length_in_pcm_frames(&handle->decoder, out_frames);
    if (result != MA_SUCCESS) {
        ma_decoder_uninit(&handle->decoder);
        free(handle);
        if (out_error != NULL) *out_error = (int32_t)result;
        return NULL;
    }
    *out_sample_rate = handle->sample_rate;
    if (out_error != NULL) *out_error = MA_SUCCESS;
    return handle;
}

LPLS_EXPORT int32_t lpls_audio_read(
    void* ptr,
    int16_t* out,
    uint64_t frame_count,
    uint64_t* frames_read
) {
    lpls_decoder_handle* handle = (lpls_decoder_handle*)ptr;
    if (handle == NULL || out == NULL || frames_read == NULL) return MA_INVALID_ARGS;
    ma_result result = ma_decoder_read_pcm_frames(
        &handle->decoder, out, frame_count, frames_read
    );
    // MP3 length estimates (especially VBR) can be slightly larger than the
    // number of decodable frames. Treat end-of-stream as a normal short read.
    if (result == MA_AT_END) return MA_SUCCESS;
    return (int32_t)result;
}

LPLS_EXPORT int32_t lpls_audio_seek(void* ptr, uint64_t frame) {
    lpls_decoder_handle* handle = (lpls_decoder_handle*)ptr;
    if (handle == NULL) return MA_INVALID_ARGS;
    return (int32_t)ma_decoder_seek_to_pcm_frame(&handle->decoder, frame);
}

LPLS_EXPORT int32_t lpls_audio_export(
    void* ptr,
    uint64_t start_frame,
    uint64_t frame_count,
    const char* out_path
) {
    lpls_decoder_handle* handle = (lpls_decoder_handle*)ptr;
    ma_encoder_config config;
    ma_encoder encoder;
    ma_result result;
    int16_t* buffer;
    uint64_t remaining;
    const uint64_t chunk = 8192;

    if (handle == NULL || out_path == NULL) return MA_INVALID_ARGS;
    if (frame_count == 0) return MA_INVALID_ARGS;

    config = ma_encoder_config_init(
        ma_encoding_format_wav, ma_format_s16, 1, handle->sample_rate
    );
    result = init_encoder(out_path, &config, &encoder);
    if (result != MA_SUCCESS) return (int32_t)result;

    result = ma_decoder_seek_to_pcm_frame(&handle->decoder, start_frame);
    if (result != MA_SUCCESS) {
        ma_encoder_uninit(&encoder);
        return (int32_t)result;
    }
    buffer = (int16_t*)malloc((size_t)chunk * sizeof(int16_t));
    if (buffer == NULL) {
        ma_encoder_uninit(&encoder);
        return (int32_t)MA_OUT_OF_MEMORY;
    }

    remaining = frame_count;
    while (result == MA_SUCCESS && remaining > 0) {
        uint64_t to_read = remaining < chunk ? remaining : chunk;
        uint64_t read = 0;
        uint64_t written = 0;

        result = ma_decoder_read_pcm_frames(&handle->decoder, buffer, to_read, &read);
        if (result == MA_AT_END) result = MA_SUCCESS;
        if (result != MA_SUCCESS) break;
        if (read == 0) break;

        result = ma_encoder_write_pcm_frames(&encoder, buffer, read, &written);
        if (result != MA_SUCCESS) break;
        if (written != read) {
            result = MA_ERROR;
            break;
        }
        remaining -= read;
    }

    free(buffer);
    ma_encoder_uninit(&encoder);
    return (int32_t)result;
}

LPLS_EXPORT void lpls_audio_close(void* ptr) {
    lpls_decoder_handle* handle = (lpls_decoder_handle*)ptr;
    if (handle == NULL) return;
    ma_decoder_uninit(&handle->decoder);
    free(handle);
}
