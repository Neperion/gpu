// gpu.js: the page's half of gpu (web.nox): the functions of the
// module "gpu", one each, over the browser's WebGPU. The program is built
// with `--js app.js`, and that glue calls them with JavaScript's own
// values: WebGPU's objects themselves, descriptors as WebGPU's
// dictionaries, strings, Uint8Arrays over the program's bytes. What they
// return goes back the same way (an object stays in the glue's table
// while the program holds it).
//
//   import { load } from "./app.js";            // (the glue; nox.js beside it)
//   import { Gpu } from "./gpu.js";
//   const gpu = new Gpu();
//   const program = await load(fetch("app.wasm"), gpu.imports());
//   gpu.attach(program);
//   await program.runMain();      // (through `suspending`: it waits for the GPU)
//
// With the media library, the program's windows are its canvases:
//   const gpu = new Gpu({ canvas: (id) => media.windows[id]?.canvas });
//   const program = await load(fetch("app.wasm"), { ...media.imports(), ...gpu.imports() });
//
// What waits (an adapter, a device, a buffer's mapping, the queue's work)
// is answered by writing it into the program's memory and waking the
// program (nox.js's `wake`): the export it runs in must have been called
// through `program.suspending`.

const DONE = 1, FAILED = 2;

// max_texture_dimension_1d -> maxTextureDimension1D
function camel(name) {
    return name.split("_").map((part, i) => {
        if (i === 0) return part;
        if (/^\d+d$/.test(part)) return part.toUpperCase();
        return part.charAt(0).toUpperCase() + part.slice(1);
    }).join("");
}

// A shader stage's constants come as a list of keys and values: WebGPU
// takes a record.
function stage(s) {
    s.constants = Object.fromEntries(s.constants.map((c) => [c.key, c.value]));
    return s;
}

// `text` into `into` (as much as it holds); its whole length in bytes.
function give(text, into) {
    const all = new TextEncoder().encode(text);
    into.set(all.subarray(0, into.length));
    return all.length;
}

export class Gpu {
    // `options.canvas(id)`: the canvas of a `WindowHandle.canvas` (by
    // default the page's id-th canvas, from 1). `options.log(text)`: where
    // the GPU's errors go (console.error).
    constructor(options = {}) {
        this.canvas = options.canvas ?? ((id) => document.getElementsByTagName("canvas")[id - 1] ?? null);
        this.log = options.log ?? ((text) => console.error(text));
        this.errors = new WeakMap();    // device -> its errors so far
        this.mapped = new WeakMap();    // buffer -> { base, bytes } while mapped
        this.adapters = new WeakMap();  // device -> its adapter (see request_device)
        this.program = null;
    }

    // After the glue's `load`: the program, whose memory gets the answers
    // of waits, whose table gets the objects they bring, and which they
    // wake.
    attach(program) {
        this.program = program;
    }

    // A wait's answer: its object (into the program's table) first, where
    // it has one, then its word.
    answer(word, state, out = 0, object = null) {
        const memory = this.program.memory.buffer;
        if (out !== 0 && object !== null) new Uint32Array(memory, out, 1)[0] = this.program.objects.put(object);
        new Uint32Array(memory, word, 1)[0] = state;
        this.program.wake(word, 0xffffffff);
    }

    watch(device) {
        this.errors.set(device, 0);
        const counted = (event) => {
            this.errors.set(device, (this.errors.get(device) ?? 0) + 1);
            this.log(`gpu: ${event.error?.message ?? event.error ?? event}`);
        };
        if (typeof device.addEventListener === "function") {
            device.addEventListener("uncapturederror", counted);
        } else {
            device.onuncapturederror = counted;
        }
        device.lost?.then((info) => {
            if (info.reason !== "destroyed") this.log(`gpu: the device was lost: ${info.message}`);
        });
    }

    imports() {
        const self = this;
        const gpu = typeof navigator !== "undefined" ? navigator.gpu : undefined;
        return {
            gpu: {
                available: () => gpu !== undefined,
                request_adapter(options, word, out) {
                    gpu.requestAdapter(options).then(
                        (adapter) => adapter ? self.answer(word, DONE, out, adapter) : self.answer(word, FAILED),
                        () => self.answer(word, FAILED));
                },
                request_device(adapter, desc, word, out) {
                    const limits = {};
                    for (const { name, value } of desc.requiredLimits) {
                        const key = camel(name);
                        if (key in adapter.limits) limits[key] = value;
                    }
                    desc.requiredLimits = limits;
                    adapter.requestDevice(desc).then(
                        (device) => {
                            // (the device keeps its adapter, even once the
                            // program drops the adapter: Chrome has been
                            // seen losing devices whose adapter was
                            // collected)
                            self.adapters.set(device, adapter);
                            self.watch(device);
                            self.answer(word, DONE, out, device);
                        },
                        (e) => {
                            self.log(`gpu: no device: ${e.message ?? e}`);
                            self.answer(word, FAILED);
                        });
                },
                adapter_info(adapter, name) {
                    const i = adapter.info ?? {};
                    return give(i.description || [i.vendor, i.architecture, i.device].filter(Boolean).join(" ") || "WebGPU", name);
                },
                limit(of, name) {
                    const value = of.limits[camel(name)];
                    return typeof value === "number" ? value : -1;
                },
                has_feature: (of, name) => of.features.has(name),
                error_count: (device) => self.errors.get(device) ?? 0,
                queue_of: (device) => device.queue,
                destroy: (o) => o.destroy?.(),
                create_buffer(device, desc) {
                    const buffer = device.createBuffer(desc);
                    if (desc.mappedAtCreation) self.mapped.set(buffer, { base: 0, bytes: new Uint8Array(buffer.getMappedRange()) });
                    return buffer;
                },
                create_texture: (device, desc) => device.createTexture(desc),
                create_view: (texture, desc) => texture.createView(desc),
                create_sampler: (device, desc) => device.createSampler(desc),
                create_shader_module: (device, label, code) => device.createShaderModule({ label, code }),
                create_bind_group_layout: (device, desc) => device.createBindGroupLayout(desc),
                create_pipeline_layout: (device, desc) => device.createPipelineLayout(desc),
                create_bind_group: (device, desc) => device.createBindGroup(desc),
                create_compute_pipeline: (device, desc) => {
                    stage(desc.compute);
                    return device.createComputePipeline(desc);
                },
                create_render_pipeline: (device, desc) => {
                    stage(desc.vertex);
                    if (desc.fragment) stage(desc.fragment);
                    return device.createRenderPipeline(desc);
                },
                create_compute_pipeline_async(device, desc, word, out) {
                    stage(desc.compute);
                    device.createComputePipelineAsync(desc).then(
                        (pipeline) => self.answer(word, DONE, out, pipeline),
                        (e) => {
                            self.log(`gpu: pipeline ${desc.label}: ${e.message ?? e}`);
                            self.answer(word, FAILED);
                        });
                },
                create_render_pipeline_async(device, desc, word, out) {
                    stage(desc.vertex);
                    if (desc.fragment) stage(desc.fragment);
                    device.createRenderPipelineAsync(desc).then(
                        (pipeline) => self.answer(word, DONE, out, pipeline),
                        (e) => {
                            self.log(`gpu: pipeline ${desc.label}: ${e.message ?? e}`);
                            self.answer(word, FAILED);
                        });
                },
                create_query_set: (device, desc) => device.createQuerySet(desc),
                create_command_encoder: (device, label) => device.createCommandEncoder({ label }),
                layout_of: (pipeline, index) => pipeline.getBindGroupLayout(index),
                size_of: (buffer) => buffer.size,
                map(buffer, write, offset, size, word) {
                    buffer.mapAsync(write ? GPUMapMode.WRITE : GPUMapMode.READ, offset, size).then(
                        () => {
                            self.mapped.set(buffer, { base: offset, bytes: new Uint8Array(buffer.getMappedRange(offset, size)) });
                            self.answer(word, DONE);
                        },
                        (e) => {
                            // (not when it was given up: unmapped or destroyed first)
                            if (e?.name !== "AbortError") self.log(`gpu: no mapping: ${e.message ?? e}`);
                            self.answer(word, FAILED);
                        });
                },
                read_mapped(buffer, offset, into) {
                    const m = self.mapped.get(buffer);
                    if (!m) throw new Error("gpu: the buffer read isn't mapped");
                    const at = offset - m.base;
                    into.set(m.bytes.subarray(at, at + into.length));
                },
                write_mapped(buffer, offset, data) {
                    const m = self.mapped.get(buffer);
                    if (!m) throw new Error("gpu: the buffer written isn't mapped");
                    m.bytes.set(data, offset - m.base);
                },
                unmap(buffer) {
                    self.mapped.delete(buffer);
                    buffer.unmap();
                },
                texture_extent: (texture) => texture,       // (its width, height and depthOrArrayLayers)
                texture_format_name: (texture, name) => give(texture.format, name),
                finish_commands: (encoder) => encoder.finish(),
                copy_buffer_to_buffer: (encoder, source, sourceOffset, dest, destOffset, size) => encoder.copyBufferToBuffer(source, sourceOffset, dest, destOffset, size),
                copy_buffer_to_texture: (encoder, source, dest, size) => encoder.copyBufferToTexture(source, dest, size),
                copy_texture_to_buffer: (encoder, source, dest, size) => encoder.copyTextureToBuffer(source, dest, size),
                copy_texture_to_texture: (encoder, source, dest, size) => encoder.copyTextureToTexture(source, dest, size),
                clear_buffer: (encoder, buffer, offset, size) => encoder.clearBuffer(buffer, offset, size),
                resolve_query_set: (encoder, set, first, count, dest, offset) => encoder.resolveQuerySet(set, first, count, dest, offset),
                begin_compute_pass: (encoder, desc) => encoder.beginComputePass(desc),
                begin_render_pass: (encoder, desc) => encoder.beginRenderPass(desc),
                set_pipeline: (pass, pipeline) => pass.setPipeline(pipeline),
                set_bind_group: (pass, index, group, offsets) => {
                    if (offsets.length === 0) pass.setBindGroup(index, group);
                    else pass.setBindGroup(index, group, offsets, 0, offsets.length);
                },
                dispatch_workgroups: (pass, x, y, z) => pass.dispatchWorkgroups(x, y, z),
                dispatch_workgroups_indirect: (pass, buffer, offset) => pass.dispatchWorkgroupsIndirect(buffer, offset),
                end: (pass) => pass.end(),
                set_vertex_buffer: (pass, slot, buffer, offset, size) => pass.setVertexBuffer(slot, buffer, offset, size),
                set_index_buffer: (pass, buffer, format, offset, size) => pass.setIndexBuffer(buffer, format, offset, size),
                set_viewport: (pass, x, y, width, height, minDepth, maxDepth) => pass.setViewport(x, y, width, height, minDepth, maxDepth),
                set_scissor_rect: (pass, x, y, width, height) => pass.setScissorRect(x, y, width, height),
                set_blend_constant: (pass, color) => pass.setBlendConstant(color),
                set_stencil_reference: (pass, reference) => pass.setStencilReference(reference),
                draw: (pass, vertices, instances, firstVertex, firstInstance) => pass.draw(vertices, instances, firstVertex, firstInstance),
                draw_indexed: (pass, indices, instances, firstIndex, baseVertex, firstInstance) => pass.drawIndexed(indices, instances, firstIndex, baseVertex, firstInstance),
                draw_indirect: (pass, buffer, offset) => pass.drawIndirect(buffer, offset),
                draw_indexed_indirect: (pass, buffer, offset) => pass.drawIndexedIndirect(buffer, offset),
                begin_occlusion_query: (pass, index) => pass.beginOcclusionQuery(index),
                end_occlusion_query: (pass) => pass.endOcclusionQuery(),
                submit: (queue, commands) => queue.submit(commands),
                write_buffer: (queue, buffer, offset, data) => queue.writeBuffer(buffer, offset, data),
                write_texture: (queue, dest, data, layout, size) => queue.writeTexture(dest, data, layout, size),
                work_done(queue, word) {
                    queue.onSubmittedWorkDone().then(
                        () => self.answer(word, DONE),
                        (e) => {
                            self.log(`gpu: the queue's work wasn't done: ${e.message ?? e}`);
                            self.answer(word, FAILED);
                        });
                },
                canvas_context(id) {
                    const canvas = self.canvas(id);
                    const context = canvas?.getContext?.("webgpu");
                    return context ? { canvas, context } : null;
                },
                preferred_format: (name) => give(gpu.getPreferredCanvasFormat(), name),
                configure(surface, config, width, height) {
                    if (surface.canvas.width !== width) surface.canvas.width = width;
                    if (surface.canvas.height !== height) surface.canvas.height = height;
                    surface.context.configure(config);
                },
                current_texture(surface) {
                    try {
                        return surface.context.getCurrentTexture();
                    } catch (e) {
                        self.log(`gpu: no texture to draw in: ${e.message ?? e}`);
                        return null;
                    }
                },
            },
        };
    }
}
