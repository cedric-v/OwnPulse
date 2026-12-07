import { beforeEach, describe, expect, it, vi } from "vitest"
import { NextRequest } from "next/server"

let currentUser: { id: string } | null = null
vi.mock("@supabase/ssr", () => ({
    createServerClient: () => ({ auth: { getUser: async () => ({ data: { user: currentUser } }) } }),
}))

import { updateSession } from "@/lib/supabase/middleware"

const req = (path: string) => new NextRequest(new URL(path, "http://localhost:3000"))
const location = (res: Response) => res.headers.get("location")

describe("updateSession (garde d'authentification)", () => {
    beforeEach(() => { currentUser = null })

    it("redirige un visiteur anonyme vers /login", async () => {
        for (const p of ["/", "/pipeline", "/settings", "/companies"]) {
            const res = await updateSession(req(p))
            expect(res.status).toBe(307)
            expect(new URL(location(res)!).pathname).toBe("/login")
        }
    })
    it("laisse un visiteur anonyme accéder à /login et /auth", async () => {
        for (const p of ["/login", "/auth/callback"]) expect((await updateSession(req(p))).status).toBe(200)
    })
    it("laisse passer un utilisateur connecté", async () => {
        currentUser = { id: "u1" }
        expect((await updateSession(req("/pipeline"))).status).toBe(200)
    })
    it("renvoie un utilisateur connecté de /login vers l'accueil", async () => {
        currentUser = { id: "u1" }
        const res = await updateSession(req("/login"))
        expect(new URL(location(res)!).pathname).toBe("/")
    })
})
