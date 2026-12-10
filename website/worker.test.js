import { describe, it } from "node:test"
import assert from "node:assert/strict"
import worker from "./worker.js"

describe("worker", () => {
  it("serves static assets without redirecting", async () => {
    const request = new Request("https://digisto.koaleygroup.dev/docs?query=1")
    const asset = new Response("page", { status: 200 })
    const response = await worker.fetch(request, {
      ASSETS: {
        fetch(received) {
          assert.equal(received, request)
          return asset
        },
      },
    })
    assert.equal(response, asset)
  })
})