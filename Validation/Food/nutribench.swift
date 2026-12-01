// NutriBench text eval for DOOP food logging. Runs Apple's on-device model (same as iPhone).
// usage: text <meals.json> <foods.json> <mode: direct|pipeline> <n> <out.jsonl>
import Foundation
import FoundationModels

struct Food: Decodable { let id: Int; let name: String; let per100: [String: Double]; let portions: [[Portion]]
    enum Portion: Decodable { case s(String), d(Double)
        init(from d: Decoder) throws { let c = try d.singleValueContainer(); if let x = try? c.decode(Double.self) { self = .d(x) } else { self = .s(try c.decode(String.self)) } } }
    var portionList: [(String, Double)] { portions.compactMap { p in if case .s(let n) = p[0], case .d(let g) = p[1] { return (n, g) }; return nil } }
}
struct Meal: Decodable { let meal_description: String; let energy: Double; let protein: Double; let carb: Double; let fat: Double }

@Generable struct Estimate { let kcal: Double; let protein: Double; let carb: Double; let fat: Double }

@Generable struct Item {
    @Guide(description: "Generic food name in USDA style, e.g. 'pizza, pepperoni, thin crust' or 'milk, chocolate, low fat'")
    let food: String
    @Guide(description: "How it was prepared or which form, if said (fried, grilled, raw, diet, whole wheat). Empty if not said.")
    let form: String
    @Guide(description: "The amount as said, e.g. '1 slice', '12 fl oz', '2 large', '1 cup'. If no amount was said, a typical single serving.")
    let amount: String
    @Guide(description: "Your best estimate of the weight in grams")
    let grams: Double
}
@Generable struct Parsed { let items: [Item] }
@Generable struct Choice {
    @Guide(description: "Number of the best matching food from the list")
    let pick: Int
    @Guide(description: "Number of the portion from the portion list that best matches the amount, or 0 to use the gram estimate")
    let portion: Int
    @Guide(description: "How many of that portion (e.g. 2 for two slices). 1 if unsure.")
    let count: Double
}

// BM25 over food names
let stop: Set<String> = ["a","an","the","of","and","with","or","in","on","to","for","from","my","i","at","some","made","nfs","ns","as","to"]
func toks(_ s: String) -> [String] {
    s.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count > 1 && !stop.contains($0) }
        .map { $0.hasSuffix("es") && $0.count > 4 ? String($0.dropLast(2)) : ($0.hasSuffix("s") && $0.count > 3 ? String($0.dropLast()) : $0) }
}
final class Index {
    let foods: [Food]; var docs: [[String: Int]] = []; var df: [String: Int] = [:]; var avg = 0.0
    init(_ f: [Food]) { foods = f
        for x in f { var tf: [String: Int] = [:]; let t = toks(x.name); for w in t { tf[w, default: 0] += 1 }; docs.append(tf); for w in Set(t) { df[w, default: 0] += 1 }; avg += Double(t.count) }
        avg /= Double(f.count) }
    func search(_ q: String, k: Int) -> [Int] {
        let qt = toks(q); let N = Double(foods.count)
        var sc: [(Int, Double)] = []
        for (i, d) in docs.enumerated() {
            var s = 0.0; let len = Double(d.values.reduce(0, +))
            for w in qt { guard let tf = d[w] else { continue }; let idf = log(1 + (N - Double(df[w]!) + 0.5) / (Double(df[w]!) + 0.5))
                s += idf * Double(tf) * 2.2 / (Double(tf) + 1.2 * (0.25 + 0.75 * len / avg)) }
            if s > 0 { sc.append((i, s)) }
        }
        return sc.sorted { $0.1 > $1.1 }.prefix(k).map(\.0)
    }
}


// Deterministic portion matching: amount text -> grams using the food's USDA portion list.
let numWords: [String: Double] = ["a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "half": 0.5, "½": 0.5, "¼": 0.25, "quarter": 0.25, "couple": 2, "few": 3, "dozen": 12]
let sizeWords: Set<String> = ["small", "medium", "large", "extra", "jumbo", "regular", "mini", "king", "snack", "fun", "thin", "thick"]
let unitAlias: [String: String] = ["tbsp": "tablespoon", "tbs": "tablespoon", "tsp": "teaspoon", "cups": "cup", "slices": "slice", "pieces": "piece", "bottles": "bottle", "cans": "can", "bars": "bar", "tablespoons": "tablespoon", "teaspoons": "teaspoon", "glass": "cup", "mug": "cup", "bowl": "cup", "packets": "packet", "bags": "bag", "sticks": "stick", "links": "link", "patties": "patty", "strips": "strip", "wings": "wing", "eggs": "egg"]
func amountParts(_ a: String) -> (count: Double, words: [String], grams: Double?) {
    let low = a.lowercased().replacingOccurrences(of: "fl oz", with: "floz").replacingOccurrences(of: "fluid ounce", with: "floz")
    let raw = low.components(separatedBy: CharacterSet(charactersIn: " ,-()")).filter { !$0.isEmpty }
    var count: Double? = nil; var words: [String] = []; var grams: Double? = nil
    for (i, w) in raw.enumerated() {
        var num: Double? = Double(w) ?? numWords[w]
        if num == nil, w.contains("/") { let f = w.split(separator: "/").compactMap { Double($0) }; if f.count == 2, f[1] != 0 { num = f[0] / f[1] } }
        if let n = num, count == nil || w != "a" {
            let next = i + 1 < raw.count ? raw[i + 1] : ""
            if ["g", "grams", "gram"].contains(next) { grams = n; continue }
            if ["oz", "ounce", "ounces"].contains(next) { grams = n * 28.35; continue }
            if ["ml"].contains(next) { grams = n; continue }
            if next == "floz" && false { grams = n * 29.6; continue }
            if ["lb", "pound", "pounds"].contains(next) { grams = n * 453.6; continue }
            if count == nil { count = n } else if w != "a" { count = count! * n }
            continue
        }
        if let g = Double(w.replacingOccurrences(of: "g", with: "")), w.hasSuffix("g"), w.count > 1 { grams = g; continue }
        words.append(unitAlias[w] ?? w)
    }
    return (count ?? 1, words, grams)
}
func portionGrams(_ f: Food, amount: String, name: String = "") -> (Double, String) {
    var (count, words, grams) = amountParts(amount); _ = count
    words += name.lowercased().split(separator: " ").map(String.init).filter { sizeWords.contains($0) }
    if let g = grams { return (g, "explicit") }
    let ps = f.portionList
    let unit = Set(words.filter { !["of", "a", "the", "my"].contains($0) })
    var best: (score: Double, g: Double, d: String)? = nil
    for (d, g) in ps where d != "Quantity not specified" {
        let dt = d.lowercased().replacingOccurrences(of: "fl oz", with: "floz").components(separatedBy: CharacterSet(charactersIn: " ,-()")).filter { !$0.isEmpty }
        var lead = 1.0
        if let first = dt.first { if let n = Double(first) { lead = n } else if first.contains("/") { let f = first.split(separator: "/").compactMap { Double($0) }; if f.count == 2, f[1] != 0 { lead = f[0] / f[1] } } }
        let dset = Set(dt.map { unitAlias[$0] ?? $0 })
        let hits = unit.intersection(dset)
        guard !hits.isEmpty else { continue }
        var score = Double(hits.count) * 2 + Double(hits.filter { !sizeWords.contains($0) }.count)
        if unit.contains(where: sizeWords.contains) && !dset.contains(where: sizeWords.contains) { score -= 0.5 }
        score -= Double(dt.count) * 0.05
        if best == nil || score > best!.score { best = (score, g / max(lead, 0.01), d) }
    }
    if let b = best { return (b.g * count, b.d) }
    if let q = ps.first(where: { $0.0 == "Quantity not specified" }) { return (q.1 * count, "typical") }
    return (100 * count, "default")
}

let a = CommandLine.arguments
let meals = try JSONDecoder().decode([Meal].self, from: Data(contentsOf: URL(fileURLWithPath: a[1])))
let foods = try JSONDecoder().decode([Food].self, from: Data(contentsOf: URL(fileURLWithPath: a[2])))
let mode = a[3], n = Int(a[4])!, out = a[5]
let idx = Index(foods)
FileManager.default.createFile(atPath: out, contents: nil)
let fh = try FileHandle(forWritingTo: URL(fileURLWithPath: out))
let opts = GenerationOptions(temperature: 0)

for (i, m) in meals.prefix(n).enumerated() {
    var est = (k: 0.0, p: 0.0, c: 0.0, f: 0.0); var detail: [String] = []
    do {
        if mode == "direct" {
            let s = LanguageModelSession(instructions: "You are a nutrition expert. Estimate total calories (kcal) and grams of protein, carbohydrate and fat for the whole meal described.")
            let r = try await s.respond(to: m.meal_description, generating: Estimate.self, options: opts).content
            est = (r.kcal, r.protein, r.carb, r.fat)
        } else {
            let s = LanguageModelSession(instructions: """
List the separate foods and drinks in the meal, each once.
A dish described with its fillings, toppings, sauce or ingredients is ONE item: 'a cup of pasta with tomato sauce, meat and vegetables' is one item 'pasta with tomato sauce and meat'; 'a burrito with meat and beans' is one item.
Only list items actually mentioned. Brand names stay whole ('3 Musketeers bar' is one bar).
Put size words (small, medium, large, fun-size) and units in the amount. A single item with no amount gets amount '1'.
""")
            let items = try await s.respond(to: m.meal_description, generating: Parsed.self, options: opts).content.items
            var seen = Set<String>()
            for it in items where seen.insert(it.food.lowercased() + "|" + it.amount.lowercased()).inserted {
                let cands = idx.search(it.food + " " + it.form, k: 8)
                guard !cands.isEmpty else { continue }
                let list = cands.enumerated().map { "\($0.offset + 1). \(foods[$0.element].name)" }.joined(separator: "\n")
                var choice = Choice(pick: 1, portion: 0, count: 1)
                let s2 = LanguageModelSession(instructions: "Match a food someone ate to a database entry and a portion.")
                let first = foods[cands[0]]
                // Pick food first, then portion of that food.
                let c1 = try await s2.respond(to: "Food eaten: \(it.food) (\(it.form)), amount: \(it.amount)\nDatabase foods:\n\(list)\nPortions are for the chosen food; answer pick, and set portion 0 for now.", generating: Choice.self, options: opts).content
                let pick = (1...cands.count).contains(c1.pick) ? cands[c1.pick - 1] : cands[0]
                let f = foods[pick]; _ = first; _ = choice
                var (grams, how) = portionGrams(f, amount: it.amount, name: it.food)
                if how == "typical" || how == "default", it.amount.lowercased().contains("fl oz") || it.amount.lowercased().contains("floz") { let (c, _, _) = amountParts(it.amount); grams = c * 29.6 * ((f.portionList.first { $0.0 == "1 fl oz" }?.1 ?? 29.6) / 29.6); how = "fl oz" }
                let g = grams / 100
                est.k += (f.per100["kcal"] ?? 0) * g; est.p += (f.per100["protein"] ?? 0) * g
                est.c += (f.per100["carb"] ?? 0) * g; est.f += (f.per100["fat"] ?? 0) * g
                detail.append("\(it.food) [\(it.amount)] -> \(f.name) @ \(Int(grams))g (\(how))")
            }
        }
    } catch { detail.append("ERROR \(error)") }
    let row: [String: Any] = ["i": i, "desc": m.meal_description, "true": [m.energy, m.protein, m.carb, m.fat], "pred": [est.k, est.p, est.c, est.f], "detail": detail]
    fh.write(try JSONSerialization.data(withJSONObject: row)); fh.write("\n".data(using: .utf8)!)
    if i % 10 == 0 { print(i, Int(m.energy), Int(est.k)); fflush(stdout) }
}
