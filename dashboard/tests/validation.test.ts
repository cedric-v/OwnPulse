import { describe, expect, it } from "vitest"
import { isValidEmail, isValidPhone } from "@/lib/validation"

describe("isValidPhone", () => {
    it.each([undefined, null, "", "   "])("accepte la valeur vide %j", (v) => expect(isValidPhone(v)).toBe(true))
    it.each(["+41 79 123 45 67", "0041 79 123 45 67", "079 123 45 67", "021.234.56.78", "(079) 123-45-67"])(
        "accepte %s", (v) => expect(isValidPhone(v)).toBe(true))
    it.each(["+41 79", "12345", "079 123 45", "+41 79 123 45 67 89 01 23 45", "abc", "0791234567890"])(
        "refuse %s", (v) => expect(isValidPhone(v)).toBe(false))
})

describe("isValidEmail", () => {
    it.each([undefined, null, "", "  "])("accepte la valeur vide %j", (v) => expect(isValidEmail(v)).toBe(true))
    it.each(["a@b.ch", " nom.prenom+tag@exemple.com "])("accepte %s", (v) => expect(isValidEmail(v)).toBe(true))
    it.each(["a@b", "a@@b.ch", "a b@c.ch", "@b.ch", "a@b.c"])("refuse %s", (v) => expect(isValidEmail(v)).toBe(false))
})
