// Copyright (C) 2026 lei.liang
import { readFileSync, renameSync, writeFileSync } from "node:fs"
import { fileURLToPath } from "node:url"

// Both CLIs load a default factory in their own runtime.
export default function toolEvents(host) {
    const tab = process.env.DT_TAB
    if (!/^[0-9]+$/.test(tab)) return {}
    const path = fileURLToPath(new URL("state/" + tab + ".state", import.meta.url))
    const tmp = path + "." + process.pid + ".tmp"
    function write(state) {
        try {
            writeFileSync(tmp, state)
            renameSync(tmp, path)
        } catch { /* A status update must never interrupt a task. */ }
    }
    if (typeof host.on !== "function") return openCode(write)

    let reason, previous
    host.on("session_start", () => write("idle"))
    host.on("agent_start", () => {
        reason = undefined
        write("running")
    })
    host.on("ui_prompt_start", () => {
        // A viewed completion has already been deleted by DialogTerminal.
        try { previous = readFileSync(path, "utf8") } catch { previous = "idle" }
        write("waiting")
    })
    host.on("ui_prompt_end", () => write(previous ?? "idle"))
    host.on("agent_end", ({ messages }) => {
        reason = messages.findLast(m => m.role === "assistant")?.stopReason
    })
    // Pi can retry or compact after agent_end.
    host.on("agent_settled", ({ aborted }) => {
        write(aborted || reason === "aborted" ? "idle" : reason === "error" ? "error" : "done")
    })
    host.on("session_shutdown", () => write("idle"))
}

function openCode(write) {
    const children = new Set(), active = new Map()
    process.once("exit", () => write("idle"))
    function event({ event: { type, properties: p } }) {
        const id = p.sessionID ?? p.info?.id
        if (!id) return
        if (type === "session.created" || type === "session.updated") {
            if (p.info?.parentID) children.add(id)
            return
        }
        if (children.has(id)) return
        const status = type === "session.status" && p.status.type
        let result = "idle"
        if (status === "busy" || status === "retry") {
            if (active.has(id)) return
            active.set(id, new Set())
        } else if (type === "session.error") {
            active.delete(id)
            if (p.error?.name !== "MessageAbortedError") result = "error"
        } else if (type === "session.idle" || status === "idle") {
            // OpenCode sends both idle events, including after failures.
            if (!active.delete(id)) return
            result = "done"
        } else if (active.has(id) && /^(permission|question)\.(v2\.)?asked$/.test(type)) {
            active.get(id).add(p.id)
        } else if (active.has(id) && /^(permission|question)\.(v2\.)?(replied|rejected)$/.test(type)) {
            active.get(id).delete(p.requestID)
        } else return
        for (const pending of active.values()) {
            if (pending.size) return write("waiting")
        }
        write(active.size ? "running" : result)
    }
    return { event }
}
