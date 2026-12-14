// cleanbench: run the cleanup cases through the app's own cleaners.
//
//   cleanbench <cases.jsonl> <prompt.txt> <out.jsonl>
//
// Systems (TextCleaner.swift and AICleaner.swift are symlinks to app/Bolo/Engine, so this is
// exactly what ships):
//   rules        TextCleaner.clean(raw)
//   fm-shipped   rules, then AICleaner.polish (app prompt, @Generable, 3 s timeout, faithfulness
//                guard; falls back to the rules text)
//   fm-prompt    rules, then Foundation Models with bench/cleanup/prompt.txt (the same prompt the
//                Qwen runs get: adds spelling-by-locale, lists, corrections, Hinglish rules), no guard
import Foundation
import FoundationModels

struct Case: Decodable { let id: String; let category: String; let locale: String; let raw: String; let expected: String }

func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }

func spelling(_ locale: String) -> String {
    switch locale {
    case "en-US": return "American English"
    case "en-GB": return "British English"
    default: return "Indian English (British-style)"
    }
}

let a = CommandLine.arguments
let cases = try String(contentsOfFile: a[1], encoding: .utf8).split(separator: "\n")
    .map { try! JSONDecoder().decode(Case.self, from: Data($0.utf8)) }
let promptTemplate = try String(contentsOfFile: a[2], encoding: .utf8)
FileManager.default.createFile(atPath: a[3], contents: nil)
let out = FileHandle(forWritingAtPath: a[3])!

func write(_ o: [String: Any]) {
    var d = try! JSONSerialization.data(withJSONObject: o, options: [.sortedKeys])
    d.append(0x0A); out.write(d)
}

let model = SystemLanguageModel.default
print("FM availability:", model.availability)

// Warm-up: the first request loads the model; time it separately.
let tw = now()
_ = try? await LanguageModelSession(instructions: "Reply with OK.").respond(to: "Hi", options: GenerationOptions(temperature: 0))
write(["type": "warmup", "system": "fm", "sec": now() - tw])

for c in cases {
    // rules
    var t = now()
    let rules = TextCleaner.clean(c.raw)
    write(["type": "case", "system": "rules", "id": c.id, "out": rules, "sec": now() - t])

    // fm-shipped
    t = now()
    let polished = await AICleaner.polish(rules)
    let shipped = polished ?? rules
    write(["type": "case", "system": "fm-shipped", "id": c.id, "out": shipped, "sec": now() - t,
           "fallback": polished == nil])

    // fm-prompt
    let instr = promptTemplate.replacingOccurrences(of: "{SPELLING}", with: spelling(c.locale))
    t = now()
    var text = ""
    var err = ""
    do {
        let s = LanguageModelSession(instructions: instr)
        text = try await s.respond(to: "Dictated text:\n\(rules)", options: GenerationOptions(temperature: 0)).content
    } catch { err = "\(error)" }
    let sec = now() - t
    var toks = -1, inToks = -1
    if #available(macOS 26.4, *) {
        toks = (try? await model.tokenCount(for: text)) ?? -1
        inToks = (try? await model.tokenCount(for: instr + "\nDictated text:\n" + rules)) ?? -1
    }
    write(["type": "case", "system": "fm-prompt", "id": c.id, "out": text.trimmingCharacters(in: .whitespacesAndNewlines),
           "sec": sec, "gen_tokens": toks, "prompt_tokens": inToks, "error": err])
    print(c.id, String(format: "%.2fs", sec), text.prefix(70).replacingOccurrences(of: "\n", with: " / "))
}
