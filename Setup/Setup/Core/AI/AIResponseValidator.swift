//
//  AIResponseValidator.swift
//  setup
//
//  Nothing a model returns reaches the interface without passing through here.
//
//  Two jobs. First, get a JSON object out of a response that may have arrived
//  fenced, prefaced or trailing — schema-constrained decoding makes that rare on
//  the primary provider and impossible to rely on across every provider. Second,
//  and more importantly: check the content. Empty required fields are rejected,
//  runaway arrays are trimmed, and any item id the model names that was not in
//  the context it was given is discarded.
//
//  That last rule is what stops a fabricated reference from becoming a tappable
//  row pointing at a device the person does not own.
//

import Foundation

enum AIValidationError: Error, Equatable {
    case noJSONFound
    case decodingFailed
    case missingRequiredContent(String)
}

struct AIResponseValidator {

    /// Ids the model was actually shown. References outside this set are dropped.
    var allowedGearIDs: Set<UUID>

    init(allowedGearIDs: Set<UUID> = []) {
        self.allowedGearIDs = allowedGearIDs
    }

    // MARK: - Purchase advice

    private struct PurchaseAdviceDTO: Decodable {
        var subject: String?
        var verdict: String?
        var fit: String?
        var confidence: String?
        var facts: [String]?
        var assessment: String?
        var worthItIf: [String]?
        var alsoNeeded: [String]?
        var relatedGearIDs: [String]?
    }

    func validatePurchaseAdvice(_ raw: String, fallbackSubject: String) throws -> PurchaseAdvice {
        let dto: PurchaseAdviceDTO = try decode(raw)

        let assessment = clean(dto.assessment)
        guard !assessment.isEmpty else {
            throw AIValidationError.missingRequiredContent("assessment")
        }

        let facts = cleanList(dto.facts, limit: 6)
        let worthItIf = cleanList(dto.worthItIf, limit: 5)

        // A verdict with nothing that would change it is a verdict the person
        // can't argue with, which makes it useless. Reject rather than show it.
        guard !worthItIf.isEmpty else {
            throw AIValidationError.missingRequiredContent("worthItIf")
        }

        let subject = clean(dto.subject)
        return PurchaseAdvice(
            subject: subject.isEmpty ? fallbackSubject : subject,
            verdict: PurchaseVerdict(rawValue: dto.verdict ?? "") ?? .wait,
            fit: SetupFit(rawValue: dto.fit ?? "") ?? .workable,
            confidence: AIConfidence(rawValue: dto.confidence ?? "") ?? .low,
            facts: facts,
            assessment: assessment,
            worthItIf: worthItIf,
            alsoNeeded: cleanList(dto.alsoNeeded, limit: 6),
            relatedGearIDs: knownIDs(from: dto.relatedGearIDs)
        )
    }

    // MARK: - Device insight

    private struct DeviceInsightDTO: Decodable {
        var summary: String?
        var confidence: String?
        var relatedGearIDs: [String]?
    }

    func validateDeviceInsight(_ raw: String) throws -> DeviceInsight {
        let dto: DeviceInsightDTO = try decode(raw)
        let summary = clean(dto.summary)
        guard !summary.isEmpty else {
            throw AIValidationError.missingRequiredContent("summary")
        }
        return DeviceInsight(
            summary: summary,
            confidence: AIConfidence(rawValue: dto.confidence ?? "") ?? .low,
            relatedGearIDs: knownIDs(from: dto.relatedGearIDs)
        )
    }

    // MARK: - Answer

    private struct AnswerDTO: Decodable {
        var answer: String?
        var confidence: String?
        var relatedGearIDs: [String]?
        var limitation: String?
    }

    func validateAnswer(_ raw: String) throws -> SetupAnswer {
        let dto: AnswerDTO = try decode(raw)
        let answer = clean(dto.answer)
        guard !answer.isEmpty else {
            throw AIValidationError.missingRequiredContent("answer")
        }
        let limitation = clean(dto.limitation)
        return SetupAnswer(
            answer: answer,
            confidence: AIConfidence(rawValue: dto.confidence ?? "") ?? .low,
            relatedGearIDs: knownIDs(from: dto.relatedGearIDs),
            limitation: limitation.isEmpty ? nil : limitation
        )
    }

    // MARK: - Product identification

    private struct IdentificationDTO: Decodable {
        var name: String?
        var brand: String?
        var modelIdentifier: String?
        var category: String?
        var connectors: [String]?
        var releaseYear: Int?
        var confidence: String?
        var caveat: String?
    }

    /// Unknown category or connector strings are dropped rather than guessed at.
    /// A hallucinated "usb4" would otherwise become a connector the compatibility
    /// engine can never match, which is worse than no connector at all.
    func validateIdentification(_ raw: String, fallbackName: String) throws -> ProductIdentification {
        let dto: IdentificationDTO = try decode(raw)

        let name = clean(dto.name)
        let category = GearCategory(rawValue: dto.category ?? "") ?? .other
        let connectors = (dto.connectors ?? []).compactMap(Connector.init(rawValue:))

        // Release years are sanity-checked against reality rather than trusted.
        let currentYear = Calendar.current.component(.year, from: Date())
        let releaseYear = dto.releaseYear.flatMap { year in
            (1970...(currentYear + 1)).contains(year) ? year : nil
        }

        return ProductIdentification(
            name: name.isEmpty ? fallbackName : name,
            brand: clean(dto.brand),
            modelIdentifier: clean(dto.modelIdentifier),
            category: category,
            connectors: Array(Set(connectors)).sorted { $0.displayName < $1.displayName },
            releaseYear: releaseYear,
            confidence: AIConfidence(rawValue: dto.confidence ?? "") ?? .low,
            caveat: clean(dto.caveat).isEmpty ? nil : clean(dto.caveat)
        )
    }

    // MARK: - Shared

    private func decode<T: Decodable>(_ raw: String) throws -> T {
        guard let data = Self.extractJSONObject(from: raw) else {
            throw AIValidationError.noJSONFound
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw AIValidationError.decodingFailed
        }
    }

    /// Finds the outermost JSON object in a response, tolerating a code fence or a
    /// sentence of preamble. Brace counting rather than a regex, because braces
    /// appear inside the strings too.
    static func extractJSONObject(from raw: String) -> Data? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let start = trimmed.firstIndex(of: "{") else { return nil }

        var depth = 0
        var inString = false
        var escaped = false
        var index = start

        while index < trimmed.endIndex {
            let character = trimmed[index]

            if escaped {
                escaped = false
            } else if character == "\\" && inString {
                escaped = true
            } else if character == "\"" {
                inString.toggle()
            } else if !inString {
                if character == "{" {
                    depth += 1
                } else if character == "}" {
                    depth -= 1
                    if depth == 0 {
                        let object = trimmed[start...index]
                        return String(object).data(using: .utf8)
                    }
                }
            }
            index = trimmed.index(after: index)
        }
        return nil
    }

    private func clean(_ value: String?) -> String {
        (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func cleanList(_ values: [String]?, limit: Int) -> [String] {
        (values ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .prefix(limit)
            .map { String($0) }
    }

    /// Keeps only ids that parse *and* were part of the context sent. When the
    /// validator was built without an allow-list, ids are parsed but not filtered —
    /// used by tests, never by the app.
    private func knownIDs(from raw: [String]?) -> [UUID] {
        let parsed = (raw ?? []).compactMap(UUID.init(uuidString:))
        guard !allowedGearIDs.isEmpty else { return parsed }
        return parsed.filter { allowedGearIDs.contains($0) }
    }
}
