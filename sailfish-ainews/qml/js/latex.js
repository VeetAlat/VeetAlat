// Turns a formula's LaTeX source into plain readable text: \frac{a}{b}
// becomes a/b, \alpha becomes α, x^2 becomes x². The forums give the
// source with every formula, and the phone has nothing to typeset it with.
// Plain ES5 (the phone's QML engine), no imports: also run by the tests
// and, through html.js, in the background thread.

var LATEX_SYMBOLS = {
    alpha: "α", beta: "β", gamma: "γ", delta: "δ", epsilon: "ε", varepsilon: "ε", zeta: "ζ",
    eta: "η", theta: "θ", vartheta: "ϑ", iota: "ι", kappa: "κ", lambda: "λ", mu: "μ", nu: "ν",
    xi: "ξ", omicron: "ο", pi: "π", varpi: "ϖ", rho: "ρ", varrho: "ϱ", sigma: "σ", varsigma: "ς",
    tau: "τ", upsilon: "υ", phi: "φ", varphi: "φ", chi: "χ", psi: "ψ", omega: "ω",
    Gamma: "Γ", Delta: "Δ", Theta: "Θ", Lambda: "Λ", Xi: "Ξ", Pi: "Π", Sigma: "Σ",
    Upsilon: "Υ", Phi: "Φ", Psi: "Ψ", Omega: "Ω",
    cdot: "·", times: "×", div: "÷", pm: "±", mp: "∓", ast: "∗", star: "⋆", circ: "∘",
    bullet: "•", oplus: "⊕", otimes: "⊗", odot: "⊙", wedge: "∧", land: "∧", vee: "∨", lor: "∨",
    cap: "∩", cup: "∪", setminus: "∖", neg: "¬", lnot: "¬", sum: " ∑", prod: " ∏", int: " ∫",
    iint: "∬", oint: "∮", bigcup: "⋃", bigcap: "⋂", bigoplus: "⨁", bigotimes: "⨂",
    bigvee: "⋁", bigwedge: "⋀", partial: "∂", nabla: "∇", infty: "∞", forall: "∀", exists: "∃",
    nexists: "∄", emptyset: "∅", varnothing: "∅", ell: "ℓ", hbar: "ℏ", Re: "ℜ", Im: "ℑ",
    aleph: "ℵ", top: "⊤", bot: "⊥", angle: "∠", triangle: "△", square: "□", Box: "□", triangleright: "▷", triangleleft: "◁",
    blacksquare: "■", dagger: "†", ddagger: "‡", prime: "′", degree: "°", checkmark: "✓",
    ldots: "…", dots: "…", cdots: "⋯", vdots: "⋮", ddots: "⋱", dotsc: "…", dotsb: "⋯",
    langle: "⟨", rangle: "⟩", lfloor: "⌊", rfloor: "⌋", lceil: "⌈", rceil: "⌉",
    lbrace: "{", rbrace: "}", lbrack: "[", rbrack: "]", vert: "|", lvert: "|", rvert: "|",
    Vert: "‖", lVert: "‖", rVert: "‖", backslash: "\\", colon: ":", surd: "√",
    lt: "<", gt: ">", And: "&", S: "§", P: "¶", pounds: "£", euro: "€"
}
// These get a space on both sides, however the author typed them.
var LATEX_RELATIONS = {
    le: "≤", leq: "≤", leqslant: "≤", ge: "≥", geq: "≥", geqslant: "≥", ne: "≠", neq: "≠",
    ll: "≪", gg: "≫", approx: "≈", approxeq: "≊", sim: "∼", simeq: "≃", cong: "≅", equiv: "≡",
    propto: "∝", "in": "∈", notin: "∉", ni: "∋", subset: "⊂", subseteq: "⊆", subsetneq: "⊊",
    supset: "⊃", supseteq: "⊇", to: "→", rightarrow: "→", longrightarrow: "⟶", leftarrow: "←",
    gets: "←", leftrightarrow: "↔", Rightarrow: "⇒", Longrightarrow: "⟹", implies: "⟹",
    Leftarrow: "⇐", Leftrightarrow: "⇔", iff: "⟺", mapsto: "↦", longmapsto: "⟼",
    uparrow: "↑", downarrow: "↓", hookrightarrow: "↪", rightsquigarrow: "⇝", mid: "|",
    parallel: "∥", perp: "⊥", models: "⊨", vDash: "⊨", vdash: "⊢", nvdash: "⊬", dashv: "⊣", prec: "≺",
    succ: "≻", preceq: "⪯", succeq: "⪰", triangleq: "≜", coloneqq: "≔", doteq: "≐", asymp: "≍",
    lesssim: "≲", gtrsim: "≳", nsim: "≁", therefore: "∴", because: "∵"
}
// Operators get the space around them that the author left after them.
var LATEX_OPERATORS = { cdot: 1, times: 1, div: 1, pm: 1, mp: 1, ast: 1, star: 1, circ: 1, oplus: 1,
    otimes: 1, odot: 1, wedge: 1, land: 1, vee: 1, lor: 1, cap: 1, cup: 1, setminus: 1,
    triangleright: 1, triangleleft: 1 }
var LATEX_BLACKBOARD = { A: "𝔸", B: "𝔹", C: "ℂ", D: "𝔻", E: "𝔼", F: "𝔽", G: "𝔾", H: "ℍ", I: "𝕀",
    J: "𝕁", K: "𝕂", L: "𝕃", M: "𝕄", N: "ℕ", O: "𝕆", P: "ℙ", Q: "ℚ", R: "ℝ", S: "𝕊", T: "𝕋",
    U: "𝕌", V: "𝕍", W: "𝕎", X: "𝕏", Y: "𝕐", Z: "ℤ", "1": "𝟙" }
var LATEX_ACCENTS = { hat: "\u0302", widehat: "\u0302", bar: "\u0304", overline: "\u0304",
    tilde: "\u0303", widetilde: "\u0303", vec: "\u20d7", dot: "\u0307", ddot: "\u0308",
    check: "\u030c", breve: "\u0306", mathring: "\u030a", underline: "\u0332" }
var LATEX_SPACES = { quad: "  ", qquad: "    ", ",": " ", ";": " ", ":": " ", " ": " ", "!": "",
    thinspace: " ", enspace: " ", space: " ", "~": " " }
// Commands with an argument that isn't shown.
var LATEX_HIDDEN = { label: 1, tag: 1, hspace: 1, vspace: 1, phantom: 1, hphantom: 1, vphantom: 1,
    color: 1, class_: 1, require: 1 }
// Commands that only size, style or place what follows them.
var LATEX_STYLES = { left: 1, right: 1, middle: 1, big: 1, Big: 1, bigg: 1, Bigg: 1, bigl: 1, bigr: 1,
    Bigl: 1, Bigr: 1, biggl: 1, biggr: 1, Biggl: 1, Biggr: 1, bigm: 1, Bigm: 1, displaystyle: 1,
    textstyle: 1, scriptstyle: 1, scriptscriptstyle: 1, limits: 1, nolimits: 1, nonumber: 1,
    notag: 1, hline: 1, centering: 1, bf: 1, rm: 1, it: 1, cal: 1, tt: 1, sf: 1, normalsize: 1,
    small: 1, large: 1, Large: 1, strut: 1, noindent: 1, boldmath: 1, allowbreak: 1 }

var SUPERSCRIPTS = { "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷",
    "8": "⁸", "9": "⁹", "+": "⁺", "-": "⁻", "−": "⁻", "=": "⁼", "(": "⁽", ")": "⁾", a: "ᵃ", b: "ᵇ",
    c: "ᶜ", d: "ᵈ", e: "ᵉ", f: "ᶠ", g: "ᵍ", h: "ʰ", i: "ⁱ", j: "ʲ", k: "ᵏ", l: "ˡ", m: "ᵐ", n: "ⁿ",
    o: "ᵒ", p: "ᵖ", r: "ʳ", s: "ˢ", t: "ᵗ", u: "ᵘ", v: "ᵛ", w: "ʷ", x: "ˣ", y: "ʸ", z: "ᶻ",
    T: "ᵀ", N: "ᴺ", R: "ᴿ", A: "ᴬ", B: "ᴮ", D: "ᴰ", E: "ᴱ", G: "ᴳ", H: "ᴴ", I: "ᴵ", J: "ᴶ",
    K: "ᴷ", L: "ᴸ", M: "ᴹ", O: "ᴼ", P: "ᴾ", U: "ᵁ", V: "ⱽ", W: "ᵂ", "′": "′", " ": "" }
var SUBSCRIPTS = { "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄", "5": "₅", "6": "₆", "7": "₇",
    "8": "₈", "9": "₉", "+": "₊", "-": "₋", "−": "₋", "=": "₌", "(": "₍", ")": "₎", a: "ₐ", e: "ₑ",
    h: "ₕ", i: "ᵢ", j: "ⱼ", k: "ₖ", l: "ₗ", m: "ₘ", n: "ₙ", o: "ₒ", p: "ₚ", r: "ᵣ", s: "ₛ",
    t: "ₜ", u: "ᵤ", v: "ᵥ", x: "ₓ", " ": "" }

// text in raised (or lowered) letters, or null when some letter has none.
// Whole words stay normal: "d_model" reads better than tiny letters.
function smallLetters(text, map) {
    if (/[a-zA-Z]{3}/.test(text)) return null
    var out = ""
    for (var i = 0; i < text.length; i++) {
        var c = text.charAt(i)
        if (!map.hasOwnProperty(c)) return null
        out += map[c]
    }
    return out
}
function tight(text) {
    return text.replace(/\s+/g, " ").replace(/ ([^a-zA-Z0-9 ]) /g, "$1").replace(/^ | $/g, "")
}
function superscript(text) {
    var t = tight(text)
    if (t === "") return ""
    if (/^[′∗*†‡°⋆]+$/.test(t)) return t
    var small = smallLetters(t, SUPERSCRIPTS)
    return small !== null ? small : "^" + (/^(\w+|.)$/.test(t) ? t : "(" + t + ")")
}
function subscript(text) {
    var t = tight(text)
    if (t === "") return ""
    var small = smallLetters(t, SUBSCRIPTS)
    return small !== null ? small : "_" + (/^([a-zA-Z0-9]+|.)$/.test(t) ? t : "(" + t + ")")
}

function latexToText(source) {
    var s = String(source), pos = 0

    function command() {            // the name after a backslash
        var m = /^(?:[a-zA-Z]+\*?|[\s\S])/.exec(s.substr(pos, 40))
        if (!m) return ""
        pos += m[0].length
        if (/^[a-zA-Z]/.test(m[0])) skipSpace()    // as LaTeX does after a name
        return m[0].replace(/\*$/, "")
    }
    function skipSpace() { while (pos < s.length && /\s/.test(s.charAt(pos))) pos++ }
    // The raw text of a {group}, for \text and names.
    function rawGroup() {
        skipSpace()
        if (s.charAt(pos) !== "{") return pos < s.length ? s.charAt(pos++) : ""
        var depth = 0, start = pos + 1
        for (; pos < s.length; pos++) {
            var c = s.charAt(pos)
            if (c === "\\") { pos++; continue }
            if (c === "{") depth++
            else if (c === "}" && --depth === 0) { pos++; return s.substring(start, pos - 1) }
        }
        return s.substring(start)
    }
    function option() {             // [an optional argument]
        skipSpace()
        if (s.charAt(pos) !== "[") return ""
        var end = s.indexOf("]", pos)
        if (end < 0) return ""
        var inner = s.substring(pos + 1, end)
        pos = end + 1
        return inner
    }
    function argument() {           // one {group}, command or character
        skipSpace()
        if (pos >= s.length) return ""
        var c = s.charAt(pos)
        if (c === "{") { pos++; return sequence("}") }
        if (c === "\\") { pos++; return run(command()) }
        pos++
        return c
    }
    function wrapped(t) {           // brackets around anything longer than one term
        t = t.replace(/^\s+|\s+$/g, "")
        return /^[^\s+\-−=·×\/,<>≤≥]*$/.test(t) || /^\([^()]*\)$/.test(t) ? t : "(" + t + ")"
    }
    function plainText(raw) {       // \text{...}: words, maybe with $maths$ inside
        return raw.replace(/\$([^$]*)\$/g, function(all, m) { return latexToText(m) })
                  .replace(/\\(?:textbf|textit|emph|mathrm|text)\{([^{}]*)\}/g, "$1")
                  .replace(/\\([_%$#&{} ])/g, "$1").replace(/\\[a-zA-Z]+/g, "").replace(/~/g, " ")
    }
    function run(name) {
        if (LATEX_SYMBOLS.hasOwnProperty(name)) return LATEX_SYMBOLS[name]
        if (LATEX_RELATIONS.hasOwnProperty(name)) return " " + LATEX_RELATIONS[name] + " "
        if (LATEX_SPACES.hasOwnProperty(name)) return LATEX_SPACES[name]
        if (LATEX_STYLES.hasOwnProperty(name)) {
            if (/^(left|right|middle|[bB]ig+[lrm]?)$/.test(name)) {
                skipSpace()
                if (s.charAt(pos) === ".") pos++   // \left. draws nothing
            }
            return ""
        }
        if (LATEX_HIDDEN.hasOwnProperty(name)) { rawGroup(); return "" }
        if (LATEX_ACCENTS.hasOwnProperty(name)) {
            var a = argument()
            return a.length === 1 ? a + LATEX_ACCENTS[name] : a
        }
        var x, y
        switch (name) {
        case "frac": case "dfrac": case "tfrac": case "cfrac": case "nicefrac": case "sfrac":
            x = argument(); y = argument()
            return wrapped(x) + "/" + wrapped(y)
        case "binom": case "dbinom": case "tbinom":
            x = argument(); y = argument()
            return "C(" + x + ", " + y + ")"
        case "sqrt":
            x = option(); y = argument()
            return (x ? superscript(latexToText(x)) : "") + "√" + wrapped(y)
        case "text": case "textrm": case "textbf": case "textit": case "textsf": case "texttt":
        case "mbox": case "hbox": case "textnormal": case "emph": case "textsc":
            return plainText(rawGroup())
        case "mathbb":
            return argument().replace(/[A-Z1]/g, function(c) { return LATEX_BLACKBOARD[c] || c })
        case "mathrm": case "mathbf": case "mathit": case "mathsf": case "mathtt": case "mathcal":
        case "mathscr": case "mathfrak": case "boldsymbol": case "bm": case "pmb": case "operatorname":
        case "mathop": case "mathbin": case "mathrel": case "mathord": case "boxed": case "ensuremath":
        case "underbrace": case "overbrace": case "smash": case "llap": case "rlap": case "mathstrut": case "cancel":
            return argument()
        case "textcolor": case "enclose": case "colorbox": case "class": case "href": case "style":
            rawGroup(); return argument()
        case "mmlToken":            // MathJax's own: \mmlToken{mtext}[...]{shown}
            rawGroup(); option(); return argument()
        case "overset": case "stackrel":
            x = argument(); y = argument()
            return " " + y.replace(/^\s+|\s+$/g, "") + superscript(x) + " "
        case "underset":
            x = argument(); y = argument()
            return y + subscript(x)
        case "substack":
            return argument().replace(/\s*\n\s*/g, ", ")
        case "xrightarrow":
            option(); x = argument()
            return " →" + superscript(x) + " "
        case "not":
            x = argument().replace(/^\s+|\s+$/g, "")
            return x === "∈" ? " ∉ " : x === "=" ? " ≠ " : " " + x + "\u0338 "
        case "bmod": case "mod":
            return " mod "
        case "pmod":
            return " (mod " + argument() + ")"
        case "begin":
            x = rawGroup().replace(/\*$/, "")
            if (x === "array" || x === "alignedat" || x === "alignat") { option(); rawGroup() }
            return sequence("\\end").replace(/^\s*\n|\n\s*$/g, "")
        case "\\": case "newline": case "cr":
            option()
            return "\n"
        case "|":
            return "‖"
        }
        if (/^[^a-zA-Z]$/.test(name)) return name      // \{ \} \_ \% \$ \#
        // A function's name (\log, \max, \Pr) or a command not known here:
        // its name says more than nothing.
        return " " + name + (/[a-zA-Z0-9\\]/.test(s.charAt(pos)) ? " " : "")
    }
    // Everything up to `end`: "}", "\end" (its {name} is taken too) or "".
    function sequence(end) {
        var out = ""
        while (pos < s.length) {
            var c = s.charAt(pos)
            if (c === "}") { pos++; if (end === "}") return out; continue }
            if (c === "{") { pos++; out += sequence("}"); continue }
            if (c === "\\") {
                pos++
                var name = command()
                if (name === "end") { rawGroup(); if (end === "\\end") return out; continue }
                var spaced = LATEX_OPERATORS.hasOwnProperty(name) && /\s/.test(s.charAt(pos - 1))
                var shown = run(name)
                out = spaced && out !== "" ? out.replace(/ $/, "") + " " + shown + " " : out + shown
                continue
            }
            if (c === "^" || c === "_") {
                pos++
                out += c === "^" ? superscript(argument()) : subscript(argument())
                if (/\s/.test(s.charAt(pos - 1))) out += " "
                continue
            }
            if (c === "&") { pos++; out += " "; continue }
            if (c === "~") { pos++; out += " "; continue }
            if (c === "%") { while (pos < s.length && s.charAt(pos) !== "\n") pos++; continue }
            if (c === "'") { pos++; out += "′"; continue }
            if (c === "=" || c === "<" || c === ">") { pos++; out += " " + c + " "; continue }
            if (/\s/.test(c)) { pos++; if (!/\s$/.test(out)) out += " "; continue }
            out += c
            pos++
        }
        return out
    }

    return sequence("").split("\n").map(function(line) {
        return line.replace(/[ \t]+/g, " ").replace(/^ | $/g, "")
                   .replace(/: = /g, ":= ").replace(/([(\[⟨]) /g, "$1").replace(/ ([)\]⟩,.;])/g, "$1")
    }).filter(function(line) { return line !== "" }).join("\n")
}
