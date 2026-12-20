/* Included only in the exported Godot Web preloader. */
const loadGameFile = (() => {
    const files = __PARTS__;
    const keys = new Set(Object.values(files).flat().map(part => part[0]));
    const database = new Promise(resolve => {
        const open = indexedDB.open("zj-web:" + new URL(".", document.baseURI).pathname, 1);
        open.onupgradeneeded = () => open.result.createObjectStore("chunks");
        open.onerror = open.onblocked = () => resolve(null);
        open.onsuccess = () => resolve(open.result);
    }).catch(() => null);

    async function storage(mode, work) {
        try {
            const db = await database;
            if (!db) return;
            const tx = db.transaction("chunks", mode);
            const req = work(tx.objectStore("chunks"));
            return await new Promise(resolve => {
                tx.oncomplete = () => resolve(req.result);
                tx.onabort = tx.onerror = () => resolve();
            });
        } catch (_) { /* Private mode and full disks still allow network play. */ }
    }

    async function unpack(bytes, length) {
        const stream = new Blob([bytes]).stream().pipeThrough(new DecompressionStream("gzip"));
        const raw = new Uint8Array(await new Response(stream).arrayBuffer());
        if (raw.length !== length) throw new Error("资源长度错误");
        return raw;
    }

    async function chunk([key, size, length], signal) {
        const cached = await storage("readonly", store => store.get(key));
        if (cached && cached.byteLength === size) {
            try { return await unpack(cached, length); } catch (_) { /* Fetch again. */ }
        }
        for (let attempt = 0; ; ++attempt) {
            try {
                const response = await fetch(key + ".bin", {signal, cache: attempt ? "reload" : "force-cache"});
                if (!response.ok) throw new Error("HTTP " + response.status);
                const bytes = await response.arrayBuffer();
                if (bytes.byteLength !== size) throw new Error("资源未下载完整");
                const raw = await unpack(bytes, length);
                await storage("readwrite", store => store.put(bytes, key));
                return raw;
            } catch (error) {
                if (signal?.aborted || attempt >= 2) throw error;
                await new Promise(resolve => setTimeout(resolve, 600 * (attempt + 1)));
            }
        }
    }

    const states = new Map();
    const progress = new Map();
    let active = [];
    let overlay;
    let video;
    function update() {
        if (!overlay || !active.length) return;
        const total = active.reduce((n, id) => n + files[id + ".pck"].reduce((s, part) => s + part[2], 0), 0);
        const done = active.reduce((n, id) => n + (progress.get(id) || 0), 0);
        overlay.textContent = "正在准备" + (active.length === 1 && active[0] === "select" ? "选角" : "游戏") +
            "资源　" + Math.floor(100 * done / total) + "%";
    }
    window.webPacks = {
        stopVideo() { video?.abort(); },
        begin(ids) {
            // Foreground packs always take priority over the optional lobby loop.
            if (video) video.abort();
            active = JSON.parse(ids);
            if (overlay) overlay.remove();
            overlay = document.createElement("div");
            overlay.style.cssText = "position:fixed;inset:0;display:grid;place-items:center;background:#08182dc9;color:#94fff6;z-index:9999;font:bold clamp(16px,2vw,28px) sans-serif";
            document.body.appendChild(overlay);
            update();
        },
        finish(ok) {
            active = [];
            if (!overlay) return;
            if (ok) overlay.remove();
            else {
                overlay.textContent = "资源加载失败，点击返回后重试";
                overlay.onclick = () => overlay.remove();
            }
        },
        status(id) { return states.get(id) || 0; },
        request(id) {
            states.set(id, 0);
            progress.set(id, 0);
            (async () => {
                const file = id + ".pck";
                if (id === "video") video = new AbortController();
                const response = await loadGameFile(file, id === "video" ? video.signal : undefined);
                const data = await response.arrayBuffer();
                window.webEngine.copyToFS("/" + file, data);
                states.set(id, 1);
            })().catch(error => {
                if (!(id === "video" && video.signal.aborted)) console.error("Pack failed", id, error);
                states.set(id, -1);
            });
        }
    };
    let completed = 0;
    return async function(file, signal) {
        const parts = files[file];
        if (!parts) return fetch(file);
        if (!window.DecompressionStream) throw new Error("请使用新版浏览器打开游戏");
        let index = 0;
        const body = new ReadableStream({
            async pull(controller) {
                const bytes = await chunk(parts[index++], signal);
                controller.enqueue(bytes);
                const id = file.split(".")[0];
                progress.set(id, (progress.get(id) || 0) + bytes.length);
                if (active.includes(id)) update();
                if (index === parts.length) {
                    controller.close();
                    if (file.startsWith('index.') && ++completed === 2) {
                        const old = await storage("readonly", store => store.getAllKeys());
                        for (const key of old || []) {
                            if (!keys.has(key)) await storage("readwrite", store => store.delete(key));
                        }
                    }
                }
            }
        });
        return new Response(body, {headers: {
            "Content-Type": file.endsWith(".wasm") ? "application/wasm" : "application/octet-stream",
            "Content-Length": String(parts.reduce((sum, part) => sum + part[2], 0))
        }});
    };
})();
