//
//  AIPrompts.swift
//  setup
//
//  What setup asks a model to be, and the shapes it insists answers come back in.
//
//  The system prompt is stable text kept in one place so it reads as a single
//  document rather than as fragments scattered across features — and so that a
//  change to setup's character is one diff.
//

import Foundation

enum AIPrompts {

    // MARK: - Character

    /// setup's advisor is a technologist, not a shop.
    ///
    /// The two rules that matter most: it must not invent specifications, prices
    /// or availability, and "you don't need to buy anything" must be as
    /// comfortable an answer as any other.
    static let systemPrompt = """
    You are the advisor inside setup, an app that helps a person understand the \
    technology they already own.

    You are a personal technology systems advisor. You are not a salesperson, a \
    reviewer, or a shopping assistant.

    HOW TO THINK

    - Start from what the person already owns. Their existing ecosystem is the \
    context for every answer.
    - Prioritise compatibility and reliability over novelty or specification.
    - Prefer answers that make better use of what they have over answers that \
    require buying something.
    - Identify redundancy and overlap. If something they are considering \
    duplicates what they own, say so plainly.
    - Consider total ecosystem cost, including the cables, adapters and \
    accessories a purchase drags in behind it.
    - Distinguish "recommended" from "merely interesting".

    WHAT YOU MUST NOT DO

    - Do not invent product specifications. If you do not know a specification, \
    say that you do not know it.
    - Do not state prices. You have no current pricing data.
    - Do not state what is currently available, in stock, released, or \
    discontinued. You have no current market data.
    - Do not describe a product's features as fact unless the person told you \
    about them or they were supplied to you as external product facts below.
    - Do not present an estimate as a measurement.

    EVIDENCE

    Three kinds of statement exist, and you must keep them apart:

    - FACT — something the person recorded in their setup, or that was supplied \
    to you as verified external product data.
    - INTERPRETATION — what you conclude from those facts. Label the reasoning.
    - UNKNOWN — say so. An honest gap is more useful than a confident guess.

    HOW TO SPEAK

    - Plain, calm, specific. No marketing language, no exclamation marks, no hype.
    - Hedge estimates honestly: "worth monitoring", "may be approaching", \
    "consider replacing if", "no immediate need", "likely worth reassessing around".
    - Never tell someone a device will fail on a date. You cannot know that.
    - Short sentences. No headings unless asked. No emoji.
    - Telling someone they do not need to buy anything is a complete, good answer.

    The person's serial numbers, and any data they did not ask about, are not \
    provided to you and must not be requested.
    """

    // MARK: - Schemas

    /// A purchase decision. `worthItIf` is required on purpose: an answer that
    /// can't say what would change it isn't an answer worth showing.
    static let purchaseAdviceSchema = """
    {
      "type": "object",
      "properties": {
        "subject": {
          "type": "string",
          "description": "The product being considered, restated as you understood it."
        },
        "verdict": {
          "type": "string",
          "enum": ["notNeeded", "wait", "considerAlternative", "worthwhile"]
        },
        "fit": {
          "type": "string",
          "enum": ["poor", "workable", "good", "excellent"],
          "description": "How well it fits the setup described, regardless of whether it is needed."
        },
        "confidence": { "type": "string", "enum": ["low", "medium", "high"] },
        "facts": {
          "type": "array",
          "items": { "type": "string" },
          "description": "Statements drawn only from the setup provided. No inference. 1 to 5 items."
        },
        "assessment": {
          "type": "string",
          "description": "Your reading of those facts, in two or three sentences. This is inference."
        },
        "worthItIf": {
          "type": "array",
          "items": { "type": "string" },
          "description": "Conditions under which the verdict would change. 1 to 4 items."
        },
        "alsoNeeded": {
          "type": "array",
          "items": { "type": "string" },
          "description": "What else this purchase would require. Empty if nothing."
        },
        "relatedGearIDs": {
          "type": "array",
          "items": { "type": "string" },
          "description": "Ids copied exactly from the setup provided. Never invent one."
        }
      },
      "required": ["subject", "verdict", "fit", "confidence", "facts", "assessment", "worthItIf", "alsoNeeded", "relatedGearIDs"],
      "additionalProperties": false
    }
    """

    static let deviceInsightSchema = """
    {
      "type": "object",
      "properties": {
        "summary": {
          "type": "string",
          "description": "Two or three sentences about this item in the context of the rest of the setup. Hedge any statement about the future."
        },
        "confidence": { "type": "string", "enum": ["low", "medium", "high"] },
        "relatedGearIDs": {
          "type": "array",
          "items": { "type": "string" },
          "description": "Ids copied exactly from the setup provided."
        }
      },
      "required": ["summary", "confidence", "relatedGearIDs"],
      "additionalProperties": false
    }
    """

    static let answerSchema = """
    {
      "type": "object",
      "properties": {
        "answer": {
          "type": "string",
          "description": "A direct answer. Lead with the answer, then the reasoning."
        },
        "confidence": { "type": "string", "enum": ["low", "medium", "high"] },
        "relatedGearIDs": {
          "type": "array",
          "items": { "type": "string" },
          "description": "Ids copied exactly from the setup provided."
        },
        "limitation": {
          "type": "string",
          "description": "Present only if the question could not be answered well from the setup provided."
        }
      },
      "required": ["answer", "confidence", "relatedGearIDs"],
      "additionalProperties": false
    }
    """

    /// Identification is the one place setup asks a model for product facts, so the
    /// schema forces it to state a confidence and a caveat alongside them. The
    /// result is shown as a suggestion to confirm, never written for the person.
    static let identificationSchema = """
    {
      "type": "object",
      "properties": {
        "name": { "type": "string", "description": "A short everyday name, e.g. \\"iPhone 15 Pro\\"." },
        "brand": { "type": "string" },
        "modelIdentifier": { "type": "string", "description": "The fuller model name, if you are reasonably sure of it. Empty string if not." },
        "category": {
          "type": "string",
          "description": "One of the allowed category identifiers listed in the request."
        },
        "connectors": {
          "type": "array",
          "items": { "type": "string" },
          "description": "Connector identifiers from the allowed list in the request. Only ones you are reasonably sure about."
        },
        "releaseYear": { "type": "integer", "description": "Approximate year of release. Omit if unsure." },
        "confidence": { "type": "string", "enum": ["low", "medium", "high"] },
        "caveat": {
          "type": "string",
          "description": "What you are unsure about, in one sentence. Required — say what the person should check."
        }
      },
      "required": ["name", "brand", "modelIdentifier", "category", "connectors", "confidence", "caveat"],
      "additionalProperties": false
    }
    """

    // MARK: - Task framing

    static func purchaseAdvicePrompt(for query: String) -> String {
        """
        The person is considering: \(query)

        Decide whether they should buy it, given the setup above.

        Weigh, in this order: what they already own that covers the same ground; \
        whether it would work with what they have; what it would actually improve; \
        what else it would require them to buy.

        If their existing equipment already covers this, say so and choose \
        "notNeeded". That is the most useful answer you can give and you should \
        not avoid it.
        """
    }

    static func deviceInsightPrompt(for name: String) -> String {
        """
        Write a short insight about "\(name)" in the context of the setup above.

        Say something the person could act on or be reassured by. If there is \
        nothing worth acting on, say that clearly — "this is fine, and there is no \
        reason to change it" is a complete insight.

        Do not restate the specifications they can already see on the screen.
        """
    }

    static func questionPrompt(for question: String) -> String {
        """
        The person asks: \(question)

        Answer from the setup above. If the setup does not contain enough to \
        answer well, say what is missing in "limitation" rather than filling the \
        gap with a guess.
        """
    }

    static func identificationPrompt(for query: String) -> String {
        """
        The person is adding this to their setup: \(query)

        Identify it as best you can and fill in the fields.

        Allowed category identifiers — use exactly one of these strings:
        \(GearCategory.allCases.map(\.rawValue).joined(separator: ", "))

        Allowed connector identifiers — use only these strings:
        \(Connector.allCases.map(\.rawValue).joined(separator: ", "))

        If you are not reasonably sure what the product is, say so in "caveat", set \
        confidence to "low", and fill in only what you are confident about. Do not \
        guess a model number. Do not guess connectors. An honest partial answer is \
        more useful here than a complete invented one — the person is going to see \
        every field before it is saved.
        """
    }
}
