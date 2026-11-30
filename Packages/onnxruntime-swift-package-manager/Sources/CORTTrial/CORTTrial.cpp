// Experimental compatibility bridge; no inference/model algorithm changes.
#include "CORTTrial.h"
#include "onnxruntime_c_api.h"
#include <cstdlib>
#include <cstring>
#include <exception>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>
namespace {
const OrtApi &api() {
    const auto *p = OrtGetApiBase()->GetApi(ORT_API_VERSION);
    if (!p) throw std::runtime_error("ONNX Runtime API version unavailable");
    return *p;
}
void check(OrtStatus *status) {
    if (!status) return;
    std::string message = api().GetErrorMessage(status);
    api().ReleaseStatus(status);
    throw std::runtime_error(message);
}
int fail(char **error, const char *message) { if (error) *error = strdup(message); return 1; }
size_t elementBytes(ONNXTensorElementDataType t) {
    switch (t) {
    case ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT: case ONNX_TENSOR_ELEMENT_DATA_TYPE_INT32: case ONNX_TENSOR_ELEMENT_DATA_TYPE_UINT32: return 4;
    case ONNX_TENSOR_ELEMENT_DATA_TYPE_DOUBLE: case ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64: case ONNX_TENSOR_ELEMENT_DATA_TYPE_UINT64: return 8;
    case ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT16: case ONNX_TENSOR_ELEMENT_DATA_TYPE_BFLOAT16: case ONNX_TENSOR_ELEMENT_DATA_TYPE_INT16: case ONNX_TENSOR_ELEMENT_DATA_TYPE_UINT16: return 2;
    case ONNX_TENSOR_ELEMENT_DATA_TYPE_BOOL: case ONNX_TENSOR_ELEMENT_DATA_TYPE_INT8: case ONNX_TENSOR_ELEMENT_DATA_TYPE_UINT8: return 1;
    default: throw std::runtime_error("Unsupported tensor element type in experimental Audio8 adapter");
    }
}
}
#define AORT_BEGIN try {
#define AORT_END } catch (const std::exception &e) { return fail(error, e.what()); } catch (...) { return fail(error, "Unknown ONNX Runtime adapter error"); } return 0;
const char *aort_version(void) { return OrtGetApiBase()->GetVersionString(); }
void aort_free(void *ptr) { free(ptr); }
int aort_env_create(int level, AORTHandle *out, char **error) { AORT_BEGIN
    OrtEnv *env = nullptr; check(api().CreateEnv(static_cast<OrtLoggingLevel>(level), "audio8-official-trial", &env)); *out = env;
AORT_END }
void aort_env_release(AORTHandle h) { if(h) api().ReleaseEnv(static_cast<OrtEnv *>(h)); }
int aort_options_create(AORTHandle *out, char **error) { AORT_BEGIN
    OrtSessionOptions *options = nullptr; check(api().CreateSessionOptions(&options)); *out = options;
AORT_END }
void aort_options_release(AORTHandle h) { if(h) api().ReleaseSessionOptions(static_cast<OrtSessionOptions *>(h)); }
int aort_options_threads(AORTHandle h, int threads, char **error) { AORT_BEGIN
    check(api().SetIntraOpNumThreads(static_cast<OrtSessionOptions *>(h), threads));
AORT_END }
int aort_session_create(AORTHandle env, const char *path, AORTHandle options, AORTHandle *out, char **error) { AORT_BEGIN
    OrtSession *session = nullptr; check(api().CreateSession(static_cast<OrtEnv *>(env), path, static_cast<OrtSessionOptions *>(options), &session)); *out = session;
AORT_END }
void aort_session_release(AORTHandle h) { if(h) api().ReleaseSession(static_cast<OrtSession *>(h)); }
int aort_session_output_count(AORTHandle h, size_t *out, char **error) { AORT_BEGIN
    check(api().SessionGetOutputCount(static_cast<OrtSession *>(h), out));
AORT_END }
int aort_session_output_name(AORTHandle h, size_t index, char **out, char **error) { AORT_BEGIN
    OrtAllocator *allocator = nullptr; check(api().GetAllocatorWithDefaultOptions(&allocator));
    char *name = nullptr; check(api().SessionGetOutputName(static_cast<OrtSession *>(h), index, allocator, &name));
    *out = strdup(name); allocator->Free(allocator, name);
AORT_END }
int aort_tensor_create(void *data, size_t bytes, int type, const int64_t *shape, size_t rank, AORTHandle *out, char **error) { AORT_BEGIN
    OrtMemoryInfo *raw = nullptr; check(api().CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &raw));
    std::unique_ptr<OrtMemoryInfo, void(*)(OrtMemoryInfo*)> mem(raw, api().ReleaseMemoryInfo);
    OrtValue *value = nullptr; check(api().CreateTensorWithDataAsOrtValue(mem.get(), data, bytes, shape, rank, static_cast<ONNXTensorElementDataType>(type), &value)); *out = value;
AORT_END }
void aort_value_release(AORTHandle h) { if(h) api().ReleaseValue(static_cast<OrtValue *>(h)); }
int aort_tensor_info(AORTHandle h, int *type, int64_t **shape, size_t *rank, size_t *count, char **error) { AORT_BEGIN
    OrtTensorTypeAndShapeInfo *raw = nullptr; check(api().GetTensorTypeAndShape(static_cast<OrtValue *>(h), &raw));
    std::unique_ptr<OrtTensorTypeAndShapeInfo, void(*)(OrtTensorTypeAndShapeInfo*)> info(raw, api().ReleaseTensorTypeAndShapeInfo);
    ONNXTensorElementDataType elementType; check(api().GetTensorElementType(info.get(), &elementType)); *type = static_cast<int>(elementType);
    check(api().GetDimensionsCount(info.get(), rank)); check(api().GetTensorShapeElementCount(info.get(), count));
    std::vector<int64_t> dimensions(*rank); check(api().GetDimensions(info.get(), dimensions.data(), dimensions.size()));
    *shape = static_cast<int64_t *>(malloc(sizeof(int64_t) * *rank));
    if (*rank && !*shape) throw std::bad_alloc();
    if (*rank) memcpy(*shape, dimensions.data(), sizeof(int64_t) * *rank);
AORT_END }
int aort_tensor_data(AORTHandle h, void **out, size_t *bytes, char **error) { AORT_BEGIN
    OrtTensorTypeAndShapeInfo *raw = nullptr; check(api().GetTensorTypeAndShape(static_cast<OrtValue *>(h), &raw));
    std::unique_ptr<OrtTensorTypeAndShapeInfo, void(*)(OrtTensorTypeAndShapeInfo*)> info(raw, api().ReleaseTensorTypeAndShapeInfo);
    ONNXTensorElementDataType type; size_t count; check(api().GetTensorElementType(info.get(), &type)); check(api().GetTensorShapeElementCount(info.get(), &count));
    *bytes = count * elementBytes(type); check(api().GetTensorMutableData(static_cast<OrtValue *>(h), out));
AORT_END }
int aort_session_run(AORTHandle h, const char *const *names, const AORTHandle *inputs, size_t inputCount, const char *const *outNames, size_t outputCount, AORTHandle *outputs, char **error) { AORT_BEGIN
    std::vector<const OrtValue *> values(inputCount); for(size_t i=0;i<inputCount;++i) values[i] = static_cast<const OrtValue *>(inputs[i]);
    std::vector<OrtValue *> result(outputCount, nullptr);
    OrtStatus *status = api().Run(static_cast<OrtSession *>(h), nullptr, names, values.data(), inputCount, outNames, outputCount, result.data());
    if (status) { for(auto *v : result) if(v) api().ReleaseValue(v); check(status); }
    for(size_t i=0;i<outputCount;++i) outputs[i] = result[i];
AORT_END }
