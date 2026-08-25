//
//  AIValidationTests.swift
//  SetupTests
//
//  The validator is the only route from a model into the interface, so these
//  tests are about what it refuses as much as what it accepts.
//

import Testing
import Foundation
@testable import Setup

struct AIValidationTests {

    // MARK: Extraction

    @Test("Bare JSON is found")
    func plainJSON() {
        let data = AIResponseValidator.extractJSONObject(from: #"{"a": 1}"#)
        #expect(data != nil)
    }

    @Test("JSON inside a code fence is found")
    func fencedJSON() throws {
        let raw = """
        Here you go:

        ```json
        {"answer": "Fine.", "confidence": "high", "relatedGearIDs": []}
        ```
        """
        let answer = try AIResponseValidator().validateAnswer(raw)
        #expect(answer.answer == "Fine.")
    }

    @Test("Prose before and after the object is ignored")
    func surroundedJSON() throws {
        let raw = #"Sure. {"answer": "Yes.", "confidence": "low", "relatedGearIDs": []} Hope that helps."#
        let answer = try AIResponseValidator().validateAnswer(raw)
        #expect(answer.answer == "Yes.")
        #expect(answer.confidence == .low)
    }

    @Test("Braces inside strings do not end the object early")
    func bracesInsideStrings() throws {
        let raw = #"{"answer": "Use the {brace} syntax", "confidence": "medium", "relatedGearIDs": []}"#
        let answer = try AIResponseValidator().validateAnswer(raw)
        #expect(answer.answer == "Use the {brace} syntax")
    }

    @Test("An escaped quote does not end the string early")
    func escapedQuotes() throws {
        let raw = #"{"answer": "They call it \"USB-C\".", "confidence": "high", "relatedGearIDs": []}"#
        let answer = try AIResponseValidator().validateAnswer(raw)
        #expect(answer.answer.contains("USB-C"))
    }

    @Test("A response with no JSON at all is rejected")
    func noJSON() {
        #expect(throws: AIValidationError.noJSONFound) {
            try AIResponseValidator().validateAnswer("I'm afraid I can't help with that.")
        }
    }

    // MARK: Content rules

    @Test("An empty answer is rejected rather than shown")
    func emptyAnswerRejected() {
        #expect(throws: AIValidationError.missingRequiredContent("answer")) {
            try AIResponseValidator().validateAnswer(#"{"answer": "   ", "confidence": "high", "relatedGearIDs": []}"#)
        }
    }

    @Test("Purchase advice with nothing that would change it is rejected")
    func adviceNeedsConditions() {
        // A verdict a person cannot argue with is not useful, so the validator
        // treats an empty worthItIf as a malformed response.
        let raw = """
        {"subject": "A dock", "verdict": "worthwhile", "fit": "good", "confidence": "high",
         "facts": ["You own a laptop."], "assessment": "It would help.",
         "worthItIf": [], "alsoNeeded": [], "relatedGearIDs": []}
        """
        #expect(throws: AIValidationError.missingRequiredContent("worthItIf")) {
            try AIResponseValidator().validatePurchaseAdvice(raw, fallbackSubject: "A dock")
        }
    }

    @Test("An unrecognised verdict falls back to waiting rather than to buying")
    func unknownVerdictIsConservative() throws {
        let raw = """
        {"subject": "A dock", "verdict": "buyItNow", "fit": "amazing", "confidence": "certain",
         "facts": [], "assessment": "Looks good.",
         "worthItIf": ["You need more ports."], "alsoNeeded": [], "relatedGearIDs": []}
        """
        let advice = try AIResponseValidator().validatePurchaseAdvice(raw, fallbackSubject: "A dock")
        #expect(advice.verdict == .wait)
        #expect(advice.fit == .workable)
        #expect(advice.confidence == .low)
    }

    @Test("Lists are trimmed rather than allowed to run away")
    func listsAreBounded() throws {
        let facts = (0..<40).map { "\"Fact \($0)\"" }.joined(separator: ", ")
        let raw = """
        {"subject": "A dock", "verdict": "wait", "fit": "good", "confidence": "high",
         "facts": [\(facts)], "assessment": "Hmm.",
         "worthItIf": ["You need ports."], "alsoNeeded": [], "relatedGearIDs": []}
        """
        let advice = try AIResponseValidator().validatePurchaseAdvice(raw, fallbackSubject: "A dock")
        #expect(advice.facts.count <= 6)
    }

    // MARK: Fabricated references

    @Test("An item id the model was never shown is dropped")
    func fabricatedIDsAreDropped() throws {
        let real = UUID()
        let invented = UUID()
        let validator = AIResponseValidator(allowedGearIDs: [real])

        let raw = """
        {"answer": "These two.", "confidence": "high",
         "relatedGearIDs": ["\(real.uuidString)", "\(invented.uuidString)"]}
        """
        let answer = try validator.validateAnswer(raw)
        #expect(answer.relatedGearIDs == [real])
    }

    @Test("An id that is not a UUID at all is dropped")
    func malformedIDsAreDropped() throws {
        let real = UUID()
        let validator = AIResponseValidator(allowedGearIDs: [real])
        let raw = """
        {"answer": "This one.", "confidence": "high", "relatedGearIDs": ["the-macbook", "\(real.uuidString)"]}
        """
        let answer = try validator.validateAnswer(raw)
        #expect(answer.relatedGearIDs == [real])
    }

    // MARK: Identification

    @Test("An unknown category becomes 'other' rather than being invented")
    func unknownCategoryFallsBack() throws {
        let raw = """
        {"name": "Widget", "brand": "Acme", "modelIdentifier": "W1",
         "category": "flyingCar", "connectors": ["usbC", "warpCore"],
         "confidence": "medium", "caveat": "Not sure about this one."}
        """
        let result = try AIResponseValidator().validateIdentification(raw, fallbackName: "Widget")
        #expect(result.category == .other)
        #expect(result.connectors == [.usbC])
        #expect(result.caveat == "Not sure about this one.")
    }

    @Test("An impossible release year is discarded")
    func absurdReleaseYearDiscarded() throws {
        let raw = """
        {"name": "Widget", "brand": "", "modelIdentifier": "",
         "category": "laptop", "connectors": [], "releaseYear": 3025,
         "confidence": "low", "caveat": "Guessing."}
        """
        let result = try AIResponseValidator().validateIdentification(raw, fallbackName: "Widget")
        #expect(result.releaseYear == nil)
    }

    @Test("A missing name falls back to what the person typed")
    func missingNameFallsBack() throws {
        let raw = """
        {"name": "", "brand": "Acme", "modelIdentifier": "",
         "category": "laptop", "connectors": [], "confidence": "low", "caveat": "Guessing."}
        """
        let result = try AIResponseValidator().validateIdentification(raw, fallbackName: "Some Laptop")
        #expect(result.name == "Some Laptop")
    }
}
