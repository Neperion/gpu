// gpu.js: the page's half of gpu (backends/web.nox): the functions of the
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

// A module's compilation messages, with places in its whole text:
// `kind\tline\tcolumn\toffset\tlength\ttext` a line each, the column in
// characters, the offset and length in UTF-8 bytes (WebGPU's are UTF-16
// units).
function message_lines(code, messages) {
    const bytes = (s) => new TextEncoder().encode(s).length;
    return messages.map((m) => {
        const before = code.slice(0, m.offset);
        const lineStart = before.lastIndexOf("\n") + 1;
        const column = m.lineNum > 0 ? [...code.slice(lineStart, m.offset)].length + 1 : 0;
        const text = m.message.replace(/[\t\n]/g, " ");
        return `${m.type}\t${m.lineNum}\t${column}\t${bytes(before)}\t${bytes(code.substr(m.offset, m.length))}\t${text}\n`;
    }).join("");
}

// Where WebGPU has no getCompilationInfo (Deno), the message from the
// error's text, which is naga's: "Shader 'x' parsing error: ...", then
// "┌─ wgsl:LINE:COLUMN" and carets under the line.
function naga_message(code, text) {
    let message = null, lineNum = 0, column = 0, carets = 0, notes = "";
    for (const l of text.split("\n")) {
        const place = /┌─ .*:(\d+):(\d+)\s*$/.exec(l);
        if (message === null && l.startsWith("Shader ")) {
            const at = l.indexOf("error: ");
            message = at >= 0 ? l.slice(at + 7) : l;
        } else if (place) {
            lineNum = +place[1];
            column = +place[2];
        } else if (!carets && l.includes("│") && l.includes("^")) {
            carets = (l.match(/\^/g) ?? []).length;
        } else if (!notes && l.startsWith("  = ")) {
            notes = l.slice(4);
        }
    }
    message = (message ?? text.trim()) + (notes ? ` (${notes})` : "");
    let offset = 0, length = 0;
    if (lineNum > 0) {
        for (let n = 1; n < lineNum && offset >= 0; n++) offset = code.indexOf("\n", offset) + 1;
        const chars = [...code.slice(offset)];
        const before = chars.slice(0, column - 1).join("").length;
        length = chars.slice(column - 1, column - 1 + Math.max(carets, 1)).join("").length;
        offset += before;
    }
    return { type: "error", message, lineNum, linePos: column, offset, length };
}

// A message as a compiler prints it: the part's name, line and column,
// then the line, marked.
function described(source, m) {
    if (m.lineNum === 0) return `gpu: ${source.label}: ${m.type}: ${m.message}`;
    let part = 0;
    while (part + 1 < source.parts.length && source.parts[part + 1].line <= m.lineNum) part++;
    const { name, line } = source.parts[part];
    const lineStart = source.code.lastIndexOf("\n", m.offset - 1) + 1;
    let lineEnd = source.code.indexOf("\n", lineStart);
    if (lineEnd < 0) lineEnd = source.code.length;
    const text = source.code.slice(lineStart, lineEnd);
    const column = [...source.code.slice(lineStart, m.offset)].length;
    const marks = " ".repeat(column) + "^".repeat(Math.max(1, [...source.code.substr(m.offset, m.length)].length));
    return `gpu: ${name}:${m.lineNum - line + 1}:${column + 1}: ${m.type}: ${m.message}\n    ${text}\n    ${marks}`;
}

// A video's frame (a VideoFrame, a <video>) drawn into `canvas`, for a
// browser whose copyExternalImageToTexture takes neither (Firefox 162).
// Whether `source` is one.
function drawVideo(source, canvas) {
    if (typeof VideoFrame !== "undefined" && source instanceof VideoFrame) {
        canvas.width = source.displayWidth;
        canvas.height = source.displayHeight;
    } else if (typeof HTMLVideoElement !== "undefined" && source instanceof HTMLVideoElement) {
        canvas.width = source.videoWidth;
        canvas.height = source.videoHeight;
    } else {
        return false;
    }
    canvas.getContext("2d").drawImage(source, 0, 0, canvas.width, canvas.height);
    return true;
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
        this.lost = new WeakMap();      // device -> its GPUDeviceLostInfo, once lost
        this.sources = new WeakMap();   // shader module -> { code, label, parts }
        this.scopes = new WeakMap();    // device -> its open error scopes: { filter, caught }, the innermost last
        this.texts = new Map();         // a wait's word -> the text its answer left
        this.program = null;
        this.frame = null;              // the canvas of drawVideo, once needed
        this.extended = null;           // whether canvases show more than white (see shows_hdr), once asked
        this.floats = null;             // whether canvases take 16-bit floats (see takes_floats), once asked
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
            this.lost.set(device, info);
            if (info.reason !== "destroyed") this.log(`gpu: the device was lost: ${info.message}`);
        });
    }

    // A module's messages: WebGPU's, or the error's own text where the
    // engine lacks getCompilationInfo. None when the GPU goes away before
    // they come (Chrome: "Instance dropped", as a page closes).
    async messages_of(module, source) {
        if (typeof module.getCompilationInfo === "function") {
            const info = await module.getCompilationInfo().catch(() => null);
            return [...(info?.messages ?? [])];
        }
        const error = await source?.error;
        return error ? [naga_message(source.code, error.message ?? String(error))] : [];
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
                    desc.requiredFeatures = desc.requiredFeatures.filter((name) => name !== "immediates" && name !== "");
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
                adapter_title(adapter, name) {
                    const i = adapter.info ?? {};
                    return give(i.description || [i.vendor, i.architecture, i.device].filter(Boolean).join(" ") || "WebGPU", name);
                },
                limit(of, name) {
                    const value = of.limits[camel(name)];
                    return typeof value === "number" ? value : -1;
                },
                // (immediates are in every device that knows WGSL's
                // immediate_address_space: no feature to ask for)
                has_feature: (of, name) => name === "" ? false : name === "immediates"
                    ? gpu.wgslLanguageFeatures?.has("immediate_address_space") ?? false
                    : of.features.has(name),
                has_wgsl: (name) => gpu.wgslLanguageFeatures?.has(name) ?? false,
                error_count: (device) => self.errors.get(device) ?? 0,
                queue_of: (device) => device.queue,
                destroy: (o) => o.destroy?.(),
                create_buffer(device, desc) {
                    const buffer = device.createBuffer(desc);
                    if (desc.mappedAtCreation) self.mapped.set(buffer, { base: 0, bytes: new Uint8Array(buffer.getMappedRange()) });
                    return buffer;
                },
                create_texture(device, desc) {
                    // (an engine without transient attachments makes an
                    // ordinary one: the bit only says it can stay on chip)
                    if ((desc.usage & 0x20) && globalThis.GPUTextureUsage?.TRANSIENT_ATTACHMENT !== 0x20) desc.usage &= ~0x20;
                    return device.createTexture(desc);
                },
                create_view: (texture, desc) => texture.createView(desc),
                create_sampler: (device, desc) => device.createSampler(desc),
                create_shader_module(device, label, code, parts) {
                    // (in a scope of its own: its errors are printed by
                    // part and line, and counted, instead of the browser's
                    // text with places in the glued text)
                    device.pushErrorScope("validation");
                    const module = device.createShaderModule({ label, code });
                    const source = { code, label, parts };
                    self.sources.set(module, source);
                    source.error = device.popErrorScope().catch(() => null);
                    source.error.then(async (error) => {
                        const messages = await self.messages_of(module, source);
                        for (const m of messages) {
                            if (m.type === "error" || error) self.log(described(source, m));
                        }
                        if (error) {
                            self.errors.set(device, (self.errors.get(device) ?? 0) + 1);
                            if (messages.length === 0) self.log(`gpu: ${label}: ${error.message}`);
                        }
                    }, () => {});
                    return module;
                },
                compilation_info(module, word, out) {
                    const source = self.sources.get(module);
                    self.messages_of(module, source).then(
                        (messages) => {
                            const text = message_lines(source?.code ?? "", messages);
                            self.texts.set(word, text);
                            new Uint32Array(self.program.memory.buffer, out, 1)[0] = new TextEncoder().encode(text).length;
                            self.answer(word, DONE);
                        },
                        () => self.answer(word, FAILED));
                },
                take_text(word, into) {
                    const text = self.texts.get(word) ?? "";
                    self.texts.delete(word);
                    return give(text, into);
                },
                adapter_details(adapter, into) {
                    const i = adapter.info ?? {};
                    const kind = (i.isFallbackAdapter ?? adapter.isFallbackAdapter) ? "cpu" : "";
                    return give([i.vendor ?? "", i.architecture ?? "", i.device ?? "", i.description ?? "", kind, i.subgroupMinSize ?? 0, i.subgroupMaxSize ?? 0, ""].join("\0"), into);
                },
                push_error_scope(device, filter) {
                    if (!self.scopes.has(device)) self.scopes.set(device, []);
                    self.scopes.get(device).push({ filter, caught: null });
                    device.pushErrorScope(filter);
                },
                // (gpu's own error: the browser's scopes know nothing of it)
                out_of_memory(device, message) {
                    const scope = self.scopes.get(device)?.findLast((s) => s.filter === "out-of-memory");
                    if (scope) {
                        scope.caught ??= message;
                        return;
                    }
                    self.errors.set(device, (self.errors.get(device) ?? 0) + 1);
                    self.log(`gpu: ${message}`);
                },
                pop_error_scope(device, word, out) {
                    const kinds = { GPUValidationError: 1, GPUOutOfMemoryError: 2, GPUInternalError: 3 };
                    const caught = self.scopes.get(device)?.pop()?.caught ?? null;
                    device.popErrorScope().then(
                        (error) => {
                            if (error) {
                                self.texts.set(word, error.message ?? "");
                                new Uint32Array(self.program.memory.buffer, out, 1)[0] = kinds[error.constructor?.name] ?? 1;
                            } else if (caught !== null) {
                                self.texts.set(word, caught);
                                new Uint32Array(self.program.memory.buffer, out, 1)[0] = kinds.GPUOutOfMemoryError;
                            } else {
                                new Uint32Array(self.program.memory.buffer, out, 1)[0] = 0;
                            }
                            self.answer(word, DONE);
                        },
                        () => self.answer(word, FAILED));
                },
                destroy_device(device) {
                    if (!self.lost.has(device)) self.lost.set(device, { reason: "destroyed", message: "the device was destroyed" });
                    device.destroy();
                },
                lost_state(device) {
                    const info = self.lost.get(device);
                    return info === undefined ? -1 : info.reason === "destroyed" ? 0 : 1;
                },
                lost_message: (device, into) => give(self.lost.get(device)?.message ?? "", into),
                debug(on, call, label) {
                    if (call === 0) on.pushDebugGroup(label);
                    else if (call === 1) on.popDebugGroup();
                    else on.insertDebugMarker(label);
                },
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
                mip_level_count: (texture) => texture.mipLevelCount,
                finish_commands: (encoder) => encoder.finish(),
                copy_buffer_to_buffer: (encoder, source, sourceOffset, dest, destOffset, size) => encoder.copyBufferToBuffer(source, sourceOffset, dest, destOffset, size),
                copy_buffer_to_texture: (encoder, source, dest, size) => encoder.copyBufferToTexture(source, dest, size),
                copy_texture_to_buffer: (encoder, source, dest, size) => encoder.copyTextureToBuffer(source, dest, size),
                copy_texture_to_texture: (encoder, source, dest, size) => encoder.copyTextureToTexture(source, dest, size),
                clear_buffer: (encoder, buffer, offset, size) => encoder.clearBuffer(buffer, offset, size),
                resolve_query_set: (encoder, set, first, count, dest, offset) => encoder.resolveQuerySet(set, first, count, dest, offset),
                begin_compute_pass: (encoder, desc) => encoder.beginComputePass(desc),
                begin_render_pass: (encoder, desc) => encoder.beginRenderPass(desc),
                create_render_bundle_encoder: (device, desc) => device.createRenderBundleEncoder(desc),
                finish_bundle: (encoder, label) => encoder.finish({ label }),
                execute_bundles: (pass, bundles) => pass.executeBundles(bundles),
                set_pipeline: (pass, pipeline) => pass.setPipeline(pipeline),
                set_bind_group: (pass, index, group, offsets) => {
                    if (offsets.length === 0) pass.setBindGroup(index, group);
                    else pass.setBindGroup(index, group, offsets, 0, offsets.length);
                },
                set_immediates: (pass, offset, data) => pass.setImmediates(offset, data),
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
                has_external_texture: (device) => typeof device.importExternalTexture === "function",
                import_external_texture(device, desc) {
                    if (!device.importExternalTexture) throw new Error("gpu: this browser has no external textures (Device.has_external_texture)");
                    return device.importExternalTexture(desc);
                },
                copy_external_image(queue, source, dest, size) {
                    try {
                        queue.copyExternalImageToTexture(source, dest, size);
                    } catch (e) {
                        if (!(e instanceof TypeError)) throw e;
                        self.frame ??= new OffscreenCanvas(1, 1);
                        if (!drawVideo(source.source, self.frame)) throw e;
                        queue.copyExternalImageToTexture({ ...source, source: self.frame }, dest, size);
                    }
                },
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
                    if (!canvas?.getContext || !globalThis.GPUCanvasContext) return null;
                    // (its context when it is configured: a canvas has one of
                    // a kind, and a page without a GPU draws in it otherwise)
                    return { canvas, context: null };
                },
                preferred_format: (name) => give(gpu.getPreferredCanvasFormat(), name),
                configure(surface, config, width, height) {
                    // (the canvas keeps the size it had: Firefox 165 reports
                    // an error for a configured one that shrinks to nothing)
                    surface.empty = width === 0 || height === 0;
                    if (surface.empty) return;
                    if (surface.canvas.width !== width) surface.canvas.width = width;
                    if (surface.canvas.height !== height) surface.canvas.height = height;
                    // (16-bit floats are for colours brighter than white; a
                    // browser that can't show them leaves toneMapping out)
                    config.toneMapping = { mode: config.format === "rgba16float" ? "extended" : "standard" };
                    surface.refused = false;
                    try {
                        surface.context ??= surface.canvas.getContext("webgpu");
                        surface.context.configure(config);
                    } catch (e) {
                        surface.refused = true;     // (the context goes on as it was before)
                        self.errors.set(config.device, (self.errors.get(config.device) ?? 0) + 1);
                        self.log(`gpu: Surface.configure: ${e.message ?? e}`);
                    }
                },
                has_size: (surface) => !surface.empty && surface.canvas.width > 0 && surface.canvas.height > 0,
                // Whether a canvas can have 16-bit floats, which no property
                // says: a tiny one tries (Firefox 165 can't).
                takes_floats(device) {
                    if (self.floats === null) {
                        try {
                            const context = new OffscreenCanvas(1, 1).getContext("webgpu");
                            context.configure({ device, format: "rgba16float" });
                            context.unconfigure();
                            self.floats = true;
                        } catch {
                            self.floats = false;
                        }
                    }
                    return self.floats;
                },
                // Whether a canvas shows colours brighter than white: the
                // screen can, and the browser takes the mode for it, which it
                // says of a canvas that has it (Chrome; not Firefox 165 or
                // Safari 27).
                shows_hdr(device) {
                    if (!globalThis.matchMedia?.("(dynamic-range: high)").matches) return false;
                    if (self.extended === null) {
                        try {
                            const context = new OffscreenCanvas(1, 1).getContext("webgpu");
                            context.configure({ device, format: "rgba16float", toneMapping: { mode: "extended" } });
                            self.extended = context.getConfiguration().toneMapping?.mode === "extended";
                            context.unconfigure();
                        } catch {
                            self.extended = false;
                        }
                    }
                    return self.extended;
                },
                current_texture(surface) {
                    if (surface.refused) return null;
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
