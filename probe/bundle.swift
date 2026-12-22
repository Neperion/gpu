// Throwaway: does Metal make and run an indirect command buffer on this Mac?
import Metal
let device = MTLCreateSystemDefaultDevice()!
let queue = device.makeCommandQueue()!
let text = """
#include <metal_stdlib>
using namespace metal;
vertex float4 corner(uint i [[vertex_id]]) { return float4(i == 1 ? 3.0 : -1.0, i == 2 ? 3.0 : -1.0, 0.0, 1.0); }
fragment float4 paint() { return float4(1.0, 0.5, 0.0, 1.0); }
"""
let library = try device.makeLibrary(source: text, options: nil)
let what = MTLRenderPipelineDescriptor()
what.vertexFunction = library.makeFunction(name: "corner")
what.fragmentFunction = library.makeFunction(name: "paint")
what.colorAttachments[0].pixelFormat = .rgba8Unorm
what.supportIndirectCommandBuffers = true
let pipeline = try device.makeRenderPipelineState(descriptor: what)
let list = MTLIndirectCommandBufferDescriptor()
list.commandTypes = [.draw]
list.inheritBuffers = false
list.inheritPipelineState = false
list.maxVertexBufferBindCount = 2
list.maxFragmentBufferBindCount = 2
let bundle = device.makeIndirectCommandBuffer(descriptor: list, maxCommandCount: 4, options: [])!
print("bundle: made, id", bundle.gpuResourceID)
let command = bundle.indirectRenderCommandAt(0)
command.setRenderPipelineState(pipeline)
command.drawPrimitives(.triangle, vertexStart: 0, vertexCount: 3, instanceCount: 1, baseInstance: 0)
let size = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 64, height: 64, mipmapped: false)
size.usage = [.renderTarget]
size.storageMode = .shared
let picture = device.makeTexture(descriptor: size)!
let pass = MTLRenderPassDescriptor()
pass.colorAttachments[0].texture = picture
pass.colorAttachments[0].loadAction = .clear
pass.colorAttachments[0].storeAction = .store
let commands = queue.makeCommandBuffer()!
let draws = commands.makeRenderCommandEncoder(descriptor: pass)!
draws.executeCommandsInBuffer(bundle, range: 0..<1)
draws.endEncoding()
commands.commit()
commands.waitUntilCompleted()
var pixel = [UInt8](repeating: 0, count: 4)
picture.getBytes(&pixel, bytesPerRow: 256, from: MTLRegionMake2D(32, 32, 1, 1), mipmapLevel: 0)
print("bundle: status", commands.status.rawValue, "error", commands.error as Any, "pixel", pixel)
