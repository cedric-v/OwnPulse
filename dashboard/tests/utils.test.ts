import { describe, expect, it } from "vitest"
import { cn, normalizeSearchText } from "@/lib/utils"
import { htmlToText } from "@/lib/html-to-text"

describe("normalizeSearchText", () => {
    it("retire les accents et la casse", () => expect(normalizeSearchText("  Yên Élodie ")).toBe("yen elodie"))
    it("gère null/undefined", () => {
        expect(normalizeSearchText(null)).toBe("")
        expect(normalizeSearchText(undefined)).toBe("")
    })
})

describe("cn", () => {
    it("fusionne les classes Tailwind en conflit", () => expect(cn("p-2", "p-4", false && "x")).toBe("p-4"))
})

describe("htmlToText", () => {
    it("convertit les sauts de ligne et retire les balises", () =>
        expect(htmlToText("<p>Un</p><p>Deux<br/>Trois</p>")).toBe("Un\nDeux\nTrois"))
    it("décode les entités courantes (hors navigateur)", () =>
        expect(htmlToText("A &amp; B &gt; C&nbsp;!")).toBe("A & B > C !"))
    it("ne laisse pas passer de balise script", () => expect(htmlToText("<script>x</script>ok")).not.toContain("<"))
    it("renvoie une chaîne vide pour une valeur vide", () => expect(htmlToText(null)).toBe(""))
})
