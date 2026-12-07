import { describe, expect, it } from "vitest"
import { DEFAULT_WORK_DAYS, countWorkDays, isoDayOfWeek, parseWorkDays } from "@/lib/prospecting"

describe("parseWorkDays", () => {
    it("trie, déduplique et filtre les valeurs invalides", () => expect(parseWorkDays("5, 1,1,9,x,3")).toEqual([1, 3, 5]))
    it("retombe sur lundi-vendredi si vide ou invalide", () => {
        expect(parseWorkDays("")).toEqual(DEFAULT_WORK_DAYS)
        expect(parseWorkDays(null)).toEqual(DEFAULT_WORK_DAYS)
        expect(parseWorkDays("0,8")).toEqual(DEFAULT_WORK_DAYS)
    })
})

describe("isoDayOfWeek", () => {
    it("lundi = 1, dimanche = 7", () => {
        expect(isoDayOfWeek(new Date(2026, 11, 7))).toBe(1) // lundi 7 décembre 2026
        expect(isoDayOfWeek(new Date(2026, 11, 13))).toBe(7)
    })
})

describe("countWorkDays", () => {
    it("compte les bornes incluses (semaine complète lun-dim = 5)", () =>
        expect(countWorkDays(new Date(2026, 11, 7), new Date(2026, 11, 13), DEFAULT_WORK_DAYS)).toBe(5))
    it("tient compte de jours personnalisés", () =>
        expect(countWorkDays(new Date(2026, 11, 7), new Date(2026, 11, 13), [6, 7])).toBe(2))
    it("renvoie 0 si début après fin", () =>
        expect(countWorkDays(new Date(2026, 11, 10), new Date(2026, 11, 7), DEFAULT_WORK_DAYS)).toBe(0))
})
