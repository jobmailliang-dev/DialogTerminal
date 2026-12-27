// Copyright (C) 2026 lei.liang
import { existsSync, readFileSync, renameSync, writeFileSync } from "node:fs"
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
    if (typeof host.on !== "function") return openCode(write, path)

    let reason, previous, prompts = 0
    function reset() {
        prompts = 0
        write("idle")
    }
    function update(state) {
        if (prompts) previous = state
        else write(state)
    }
    host.on("session_start", reset)
    host.on("agent_start", () => {
        reason = undefined
        update("running")
    })
    host.on("ui_prompt_start", () => {
        if (prompts++) return
        // A viewed completion has already been deleted by DialogTerminal.
        try { previous = readFileSync(path, "utf8") } catch { previous = "idle" }
        write("waiting")
    })
    host.on("ui_prompt_end", () => {
        if (!prompts) return
        if (--prompts === 0) write(previous)
    })
    host.on("agent_end", ({ messages }) => {
        reason = messages.findLast(m => m.role === "assistant")?.stopReason
    })
    // Pi can retry or compact after agent_end.
    host.on("agent_settled", ({ aborted }) => {
        update(aborted || reason === "aborted" ? "idle" : reason === "error" ? "error" : "done")
    })
    host.on("session_shutdown", reset)
}

function openCode(write, path) {
    const children = new Set(), active = new Map(), failed = new Set(), unread = new Set()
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
        // DialogTerminal acknowledges all visible completions by removing the tab file.
        if (unread.size && !failed.size && !active.size && !existsSync(path)) unread.clear()
        if (status === "busy" || status === "retry") {
            if (active.has(id)) return
            unread.delete(id)
            failed.delete(id)
            active.set(id, new Set())
        } else if (type === "session.error") {
            unread.delete(id)
            active.delete(id)
            if (p.error?.name === "MessageAbortedError") failed.delete(id)
            else failed.add(id)
        } else if (type === "session.deleted") {
            if (!failed.delete(id) && !active.delete(id) && !unread.delete(id)) return
        } else if (type === "session.idle" || status === "idle") {
            // OpenCode sends both idle events, including after failures.
            if (!active.delete(id)) return
            unread.add(id)
        } else if (active.has(id) && /^(permission|question)\.(v2\.)?asked$/.test(type)) {
            active.get(id).add(p.id)
        } else if (active.has(id) && /^(permission|question)\.(v2\.)?(replied|rejected)$/.test(type)) {
            active.get(id).delete(p.requestID)
        } else return
        if (failed.size) return write("error")
        for (const pending of active.values()) {
            if (pending.size) return write("waiting")
        }
        write(active.size ? "running" : unread.size ? "done" : "idle")
    }
    return { event }
}
