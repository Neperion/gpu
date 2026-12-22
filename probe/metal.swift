// Throwaway: does Metal itself compile and run a kernel on this Mac?
import Metal
let device = MTLCreateSystemDefaultDevice()!
print("metal:", device.name, device.architecture.name, "tier", device.argumentBuffersSupport.rawValue, "unified", device.hasUnifiedMemory, "set", device.recommendedMaxWorkingSetSize, "largest", device.maxBufferLength)
for (name, family) in [("apple", 1000), ("mac", 2000), ("common", 3000), ("metal", 5000)] {
    var has: [Int] = []
    for n in 1...12 { if let f = MTLGPUFamily(rawValue: family + n), device.supportsFamily(f) { has.append(n) } }
    print("metal: family", name, has)
}
print("metal: timestamps", device.counterSets?.map { $0.name } as Any, "bc", device.supportsBCTextureCompression, "barycentric", device.supportsShaderBarycentricCoordinates, "threads", device.maxThreadsPerThreadgroup)
let text = """
#include <metal_stdlib>
using namespace metal;
kernel void twice(device uint* x [[buffer(0)]], uint i [[thread_position_in_grid]]) { x[i] = i * 2 + \(Int.random(in: 1...9999)); }
"""
do {
    let library = try device.makeLibrary(source: text, options: nil)
    let pipeline = try device.makeComputePipelineState(function: library.makeFunction(name: "twice")!)
    let buffer = device.makeBuffer(length: 64, options: .storageModeShared)!
    let queue = device.makeCommandQueue()!
    let commands = queue.makeCommandBuffer()!
    let pass = commands.makeComputeCommandEncoder()!
    pass.setComputePipelineState(pipeline)
    pass.setBuffer(buffer, offset: 0, index: 0)
    pass.dispatchThreads(MTLSize(width: 16, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 1, height: 1, depth: 1))
    pass.endEncoding()
    commands.commit()
    commands.waitUntilCompleted()
    let items = buffer.contents().bindMemory(to: UInt32.self, capacity: 16)
    print("metal: status", commands.status.rawValue, "error", commands.error as Any, "items", items[0], items[1], items[15])
} catch { print("metal: failed:", error) }
