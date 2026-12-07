import { describe, expect, it } from "vitest"
import { readFileSync, readdirSync } from "node:fs"
import path from "node:path"

// Garde-fous statiques sur le SQL : l'accès anonyme (extension) doit rester
// limité à des fonctions RPC en liste blanche, jamais à des tables.
const root = path.resolve(__dirname, "../../supabase")
const files = [
    "schema.sql",
    ...readdirSync(path.join(root, "migrations")).filter((f) => f.endsWith(".sql")).map((f) => `migrations/${f}`),
]
const sql = (f: string) => readFileSync(path.join(root, f), "utf8").replace(/--.*$/gm, "")

describe("schema et migrations SQL", () => {
    it("les migrations sont numérotées, uniques et triables", () => {
        const names = files.filter((f) => f.startsWith("migrations/")).map((f) => path.basename(f))
        expect(names.length).toBeGreaterThan(0)
        for (const n of names) expect(n).toMatch(/^\d{14}_[a-z0-9_]+\.sql$/)
        const versions = names.map((n) => n.split("_")[0])
        expect(new Set(versions).size).toBe(versions.length)
    })

    // Les migrations historiques ont pu accorder des droits temporaires (ex. la vue
    // contact_urls) ; on vérifie l'état cumulé après application de toutes les migrations.
    it("aucun droit de table pour anon une fois toutes les migrations appliquées", () => {
        const anonTables = new Set<string>()
        for (const f of files.filter((x) => x.startsWith("migrations/"))) {
            const stmts = [...sql(f).matchAll(/\b(grant|revoke)\s+([^;]+?)\s+on\s+([^;]+?)\s+(?:to|from)\s+([^;]+);/gi)]
            for (const [, verb, , target, roles] of stmts) {
                if (!/\banon\b/i.test(roles) || /^function\b/i.test(target.trim())) continue
                const t = target.trim().replace(/^table\s+/i, "").replace(/^public\./i, "").toLowerCase()
                if (/^grant$/i.test(verb)) anonTables.add(t)
                else anonTables.delete(t)
            }
        }
        expect([...anonTables]).toEqual([])
    })

    it("schema.sql n'accorde aucun droit de table à anon", () => {
        const stmts = [...sql("schema.sql").matchAll(/\bgrant\s+([^;]+?)\s+on\s+([^;]+?)\s+to\s+([^;]+);/gi)]
        for (const [, , target, roles] of stmts)
            if (/\banon\b/i.test(roles)) expect(target.trim()).toMatch(/^function\b/i)
    })

    it("schema.sql active la RLS sur chaque table", () => {
        const s = sql("schema.sql")
        const tables = [...s.matchAll(/create table (?:if not exists )?(?:public\.)?(\w+)/gi)].map((m) => m[1])
        expect(tables.length).toBeGreaterThan(0)
        for (const t of tables)
            expect(s).toMatch(new RegExp(`alter table (?:public\\.)?${t}\\s+enable row level security`, "i"))
    })
})
