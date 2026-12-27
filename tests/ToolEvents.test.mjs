import assert from "node:assert/strict"
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { test } from "node:test"
import { pathToFileURL } from "node:url"

test("Pi and OpenCode keep independent tab state", async t => {
    const root = mkdtempSync(join(tmpdir(), "DT 测试 '")), original = process.env.DT_TAB
    t.after(() => {
        if (original === undefined) delete process.env.DT_TAB
        else process.env.DT_TAB = original
        rmSync(root, { recursive: true, force: true })
    })
    const script = join(root, "ToolEvents.mjs"), file = id => join(root, "state", id + ".state")
    mkdirSync(join(root, "state"))
    copyFileSync(new URL("../src/ToolEvents.mjs", import.meta.url), script)
    const { default: load } = await import(pathToFileURL(script))
    process.env.DT_TAB = "invalid"
    assert.deepEqual(load({}), {})
    process.env.DT_TAB = "1"
    const pi = {}
    load({ on(name, fn) { pi[name] = fn } })
    process.env.DT_TAB = "2"
    const plugin = load({})
    const send = (type, properties = {}) => plugin.event({ event: { type, properties: { sessionID: "main", ...properties } } })
    const status = (type, sessionID = "main") => send("session.status", { sessionID, status: { type } })
    function check(first, second) {
        assert.equal(readFileSync(file(1), "utf8"), first)
        assert.equal(readFileSync(file(2), "utf8"), second)
    }

    pi.session_start()
    pi.agent_start()
    status("busy")
    pi.ui_prompt_start()
    pi.ui_prompt_start()
    pi.ui_prompt_end()
    check("waiting", "running")
    pi.ui_prompt_end()
    pi.agent_end({ messages: [{ role: "assistant", stopReason: "error" }] })
    send("session.created", { sessionID: "child", info: { parentID: "main" } })
    status("busy", "child")
    send("session.error", { sessionID: "child" })
    status("idle", "child")
    check("running", "running")
    pi.agent_start()
    pi.agent_end({ messages: [{ role: "assistant", stopReason: "stop" }] })
    pi.agent_settled({ aborted: false })
    send("permission.asked", { id: "a" })
    send("question.asked", { id: "b" })
    send("permission.replied", { requestID: "a" })
    status("busy")
    check("done", "waiting")
    rmSync(file(1))
    pi.ui_prompt_start()
    pi.ui_prompt_end()
    send("question.rejected", { requestID: "b" })
    check("idle", "running")
    pi.agent_start()
    pi.agent_end({ messages: [{ role: "assistant", stopReason: "error" }, { role: "toolResult" }] })
    pi.agent_settled({ aborted: false })
    send("session.error", { error: { name: "APIError" } })
    status("idle")
    send("session.idle")
    check("error", "error")
    pi.agent_start()
    pi.agent_settled({ aborted: true })
    status("retry")
    send("session.error", { error: { name: "MessageAbortedError" } })
    send("session.idle")
    check("idle", "idle")
    pi.session_shutdown()
    status("busy")
    status("busy", "other")
    status("idle", "other")
    check("idle", "running")
    send("session.idle")
    check("idle", "done")
    rmSync(file(2))
    status("idle")
    assert.throws(() => readFileSync(file(2)), { code: "ENOENT" })
    status("busy")
    status("busy", "other")
    send("session.error", { error: { name: "APIError" } })
    check("idle", "error")
    status("idle", "other")
    check("idle", "error")
    status("retry")
    check("idle", "running")
    status("idle")
    check("idle", "done")

    pi.agent_start()
    pi.ui_prompt_start()
    pi.ui_prompt_start()
    pi.agent_settled({ aborted: false })
    pi.ui_prompt_end()
    send("session.error")
    send("session.error", { sessionID: "other" })
    status("retry")
    check("waiting", "error")
    pi.ui_prompt_end()
    send("session.deleted", { sessionID: "other" })
    check("done", "running")

    const results = []
    for (const deleteFirst of [false, true]) {
        status("busy")
        status("busy", "other")
        send("session.error")
        if (deleteFirst) send("session.deleted")
        status("idle", "other")
        if (!deleteFirst) send("session.deleted")
        results.push(readFileSync(file(2), "utf8"))
    }
    assert.deepEqual(results, ["done", "done"])
    rmSync(file(2))
    status("busy")
    send("session.deleted")
    check("done", "idle")
})
