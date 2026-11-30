// Experimental Audio8 adapter. The linked ONNX Runtime 1.24.2 is Microsoft MIT-licensed.
#ifndef CORT_TRIAL_H
#define CORT_TRIAL_H
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef void *AORTHandle;
const char *aort_version(void);
void aort_free(void *ptr);
int aort_env_create(int level, AORTHandle *out, char **error);
void aort_env_release(AORTHandle handle);
int aort_options_create(AORTHandle *out, char **error);
void aort_options_release(AORTHandle handle);
int aort_options_threads(AORTHandle handle, int threads, char **error);
int aort_session_create(AORTHandle env, const char *path, AORTHandle options, AORTHandle *out, char **error);
void aort_session_release(AORTHandle handle);
int aort_session_output_count(AORTHandle session, size_t *out, char **error);
int aort_session_output_name(AORTHandle session, size_t index, char **out, char **error);
int aort_tensor_create(void *data, size_t bytes, int element_type, const int64_t *shape, size_t rank, AORTHandle *out, char **error);
void aort_value_release(AORTHandle handle);
int aort_tensor_info(AORTHandle handle, int *element_type, int64_t **shape, size_t *rank, size_t *count, char **error);
int aort_tensor_data(AORTHandle handle, void **out, size_t *bytes, char **error);
int aort_session_run(AORTHandle session, const char *const *input_names, const AORTHandle *inputs, size_t input_count,
    const char *const *output_names, size_t output_count, AORTHandle *outputs, char **error);
#ifdef __cplusplus
}
#endif
#endif
