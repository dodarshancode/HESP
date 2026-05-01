#include <cuda_runtime.h>

#include <cstdlib>
#include <iostream>
#include <utility>

#include "../util.h"
#include "stream-util.h"

namespace {

inline void cudaCheck(cudaError_t err, const char* what) {
    if (err != cudaSuccess) {
        std::cerr << "CUDA error in " << what << ": " << cudaGetErrorString(err) << std::endl;
        std::exit(1);
    }
}

void parseCLA_1d_cuda(int argc, char* const* argv, size_t& nx, size_t& nItWarmUp, size_t& nIt, int& blockSize) {
    parseCLA_1d(argc, argv, nx, nItWarmUp, nIt);
    blockSize = 256;

    int i = 1 + 3;
    if (argc > i) blockSize = std::atoi(argv[i]);
    if (blockSize <= 0) blockSize = 256;
}

__global__ void streamKernel(size_t nx, const double* __restrict__ src, double* __restrict__ dest) {
    size_t idx = static_cast<size_t>(blockIdx.x) * static_cast<size_t>(blockDim.x) + static_cast<size_t>(threadIdx.x);
    size_t stride = static_cast<size_t>(gridDim.x) * static_cast<size_t>(blockDim.x);

    for (size_t i = idx; i < nx; i += stride) {
        dest[i] = src[i] + 1.0;
    }
}

} // namespace

int main(int argc, char* argv[]) {
    size_t nx, nItWarmUp, nIt;
    int blockSize;
    parseCLA_1d_cuda(argc, argv, nx, nItWarmUp, nIt, blockSize);

    std::cout << "  block size:    " << blockSize << "\n";

    // Host buffers (for init + final correctness check)
    auto h_src = new double[nx];
    initStream(h_src, nx);

    // Device buffers
    double* d_src = nullptr;
    double* d_dest = nullptr;
    cudaCheck(cudaMalloc(&d_src, nx * sizeof(double)), "cudaMalloc(d_src)");
    cudaCheck(cudaMalloc(&d_dest, nx * sizeof(double)), "cudaMalloc(d_dest)");

    cudaCheck(cudaMemcpy(d_src, h_src, nx * sizeof(double), cudaMemcpyHostToDevice), "cudaMemcpy H2D d_src");

    int gridSize = static_cast<int>((nx + static_cast<size_t>(blockSize) - 1) / static_cast<size_t>(blockSize));
    if (gridSize < 1) gridSize = 1;

    // warm-up
    for (size_t i = 0; i < nItWarmUp; ++i) {
        streamKernel<<<gridSize, blockSize>>>(nx, d_src, d_dest);
        cudaCheck(cudaGetLastError(), "streamKernel launch (warm-up)");
        std::swap(d_src, d_dest);
    }
    cudaCheck(cudaDeviceSynchronize(), "cudaDeviceSynchronize (after warm-up)");

    // timed measurement using CUDA events
    cudaEvent_t startEvt{}, stopEvt{};
    cudaCheck(cudaEventCreate(&startEvt), "cudaEventCreate(start)");
    cudaCheck(cudaEventCreate(&stopEvt), "cudaEventCreate(stop)");

    cudaCheck(cudaEventRecord(startEvt), "cudaEventRecord(start)");
    for (size_t i = 0; i < nIt; ++i) {
        streamKernel<<<gridSize, blockSize>>>(nx, d_src, d_dest);
        cudaCheck(cudaGetLastError(), "streamKernel launch (timed)");
        std::swap(d_src, d_dest);
    }
    cudaCheck(cudaEventRecord(stopEvt), "cudaEventRecord(stop)");
    cudaCheck(cudaEventSynchronize(stopEvt), "cudaEventSynchronize(stop)");

    float elapsedMs = 0.0f;
    cudaCheck(cudaEventElapsedTime(&elapsedMs, startEvt, stopEvt), "cudaEventElapsedTime");

    const double elapsedSeconds = 1e-3 * static_cast<double>(elapsedMs);

    // Print stats in the same format as CPU versions
    std::cout << "  #cells / #it:  " << nx << " / " << nIt << "\n";
    std::cout << "  elapsed time:  " << elapsedMs << " ms\n";
    std::cout << "  per iteration: " << elapsedMs / static_cast<double>(nIt) << " ms\n";
    std::cout << "  MLUP/s:        " << 1e-6 * static_cast<double>(nx) * static_cast<double>(nIt) / elapsedSeconds << "\n";
    std::cout << "  bandwidth:     "
              << 1e-9 * static_cast<double>(streamNumReads + streamNumWrites) * static_cast<double>(sizeof(double))
                     * static_cast<double>(nx) * static_cast<double>(nIt) / elapsedSeconds
              << " GB/s\n";

    // copy back and check
    cudaCheck(cudaMemcpy(h_src, d_src, nx * sizeof(double), cudaMemcpyDeviceToHost), "cudaMemcpy D2H (result)");
    checkSolutionStream(h_src, nx, nIt + nItWarmUp);

    cudaCheck(cudaEventDestroy(startEvt), "cudaEventDestroy(start)");
    cudaCheck(cudaEventDestroy(stopEvt), "cudaEventDestroy(stop)");

    cudaCheck(cudaFree(d_src), "cudaFree(d_src)");
    cudaCheck(cudaFree(d_dest), "cudaFree(d_dest)");

    delete[] h_src;

    return 0;
}
