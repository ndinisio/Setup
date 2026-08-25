//
//  AIServiceTests.swift
//  SetupTests
//
//  The fallback chain, tested against the failure modes it exists for.
//
//  The rules under test: a transient failure retries once on the same provider;
//  a rejected key moves straight to the fallback; a refusal does not fall back at
//  all; and a malformed response is retried before the fallback is asked.
//

import Testing
import Foundation
@testable import Setup

@MainActor
struct AIServiceTests {

    private func service(_ providers: [any AIProvider]) -> AIService {
        AIService(credentials: InMemoryCredentialStore(), providers: providers)
    }

    private let inventory = [
        Fixture.gear("Laptop", category: .laptop, connectors: [.usbC], ageMonths: 12),
        Fixture.gear("Phone", category: .phone, connectors: [.usbC], ageMonths: 6)
    ]

    // MARK: Success

    @Test("A working primary answers without touching the fallback")
    func primarySucceeds() async throws {
        let claude = StubProvider(id: .claude, outcomes: [.success(StubResponse.answer)])
        let groq = StubProvider(id: .groq, outcomes: [.success(StubResponse.answer)])

        let answer = try await service([claude, groq]).answer(question: "How am I doing?", inventory: inventory)

        #expect(answer.answer == "Your setup is fine.")
        #expect(claude.calls == 1)
        #expect(groq.calls == 0)
    }

    // MARK: Fallback

    @Test("A rejected key moves to the fallback without retrying the primary")
    func authenticationFailureFallsBack() async throws {
        let claude = StubProvider(id: .claude, outcomes: [.failure(.authenticationFailed(.claude))])
        let groq = StubProvider(id: .groq, outcomes: [.success(StubResponse.answer)])

        let answer = try await service([claude, groq]).answer(question: "How am I doing?", inventory: inventory)

        #expect(answer.answer == "Your setup is fine.")
        #expect(claude.calls == 1, "an invalid key should not be retried")
        #expect(groq.calls == 1)
    }

    @Test("A transient failure retries the primary before falling back")
    func transientFailureRetriesFirst() async throws {
        let claude = StubProvider(id: .claude, outcomes: [
            .failure(.serverError(.claude, status: 529)),
            .failure(.serverError(.claude, status: 529))
        ])
        let groq = StubProvider(id: .groq, outcomes: [.success(StubResponse.answer)])

        let answer = try await service([claude, groq]).answer(question: "How am I doing?", inventory: inventory)

        #expect(answer.answer == "Your setup is fine.")
        #expect(claude.calls == 2, "a transient failure earns exactly one retry")
        #expect(groq.calls == 1)
    }

    @Test("A refusal is final and is never asked of a second model")
    func refusalDoesNotFallBack() async {
        let claude = StubProvider(id: .claude, outcomes: [.failure(.refused(.claude, reason: nil))])
        let groq = StubProvider(id: .groq, outcomes: [.success(StubResponse.answer)])

        await #expect(throws: AIError.refused(.claude, reason: nil)) {
            try await service([claude, groq]).answer(question: "How am I doing?", inventory: inventory)
        }
        #expect(groq.calls == 0, "asking a second model the same refused question only doubles the wait")
    }

    @Test("An oversized context is not handed to a provider with a smaller window")
    func contextTooLargeDoesNotFallBack() async {
        let claude = StubProvider(id: .claude, outcomes: [.failure(.contextTooLarge(.claude))])
        let groq = StubProvider(id: .groq, outcomes: [.success(StubResponse.answer)])

        await #expect(throws: AIError.contextTooLarge(.claude)) {
            try await service([claude, groq]).answer(question: "How am I doing?", inventory: inventory)
        }
        #expect(groq.calls == 0)
    }

    @Test("An unusable response is retried, then handed to the fallback")
    func malformedResponseRetriesThenFallsBack() async throws {
        let claude = StubProvider(id: .claude, outcomes: [
            .success("I'm not going to give you JSON."),
            .success("Still no JSON.")
        ])
        let groq = StubProvider(id: .groq, outcomes: [.success(StubResponse.answer)])

        let answer = try await service([claude, groq]).answer(question: "How am I doing?", inventory: inventory)

        #expect(answer.answer == "Your setup is fine.")
        #expect(claude.calls == 2)
        #expect(groq.calls == 1)
    }

    @Test("When both providers fail the most informative error survives")
    func mostInformativeErrorWins() async {
        // Groq fails last, but a rejected key is the thing worth telling someone.
        let claude = StubProvider(id: .claude, outcomes: [.failure(.authenticationFailed(.claude))])
        let groq = StubProvider(id: .groq, outcomes: [.failure(.network(.groq))])

        await #expect(throws: AIError.authenticationFailed(.claude)) {
            try await service([claude, groq]).answer(question: "How am I doing?", inventory: inventory)
        }
    }

    // MARK: Configuration

    @Test("With no provider configured, nothing is attempted")
    func noProvidersConfigured() async {
        let claude = StubProvider(id: .claude, isConfigured: false, outcomes: [.success(StubResponse.answer)])
        let groq = StubProvider(id: .groq, isConfigured: false, outcomes: [.success(StubResponse.answer)])
        let service = service([claude, groq])

        #expect(!service.isConfigured)
        await #expect(throws: AIError.notConfigured(.claude)) {
            try await service.answer(question: "How am I doing?", inventory: inventory)
        }
        #expect(claude.calls == 0)
        #expect(groq.calls == 0)
    }

    @Test("An unconfigured primary is skipped, not failed on")
    func unconfiguredPrimaryIsSkipped() async throws {
        let claude = StubProvider(id: .claude, isConfigured: false, outcomes: [.success(StubResponse.answer)])
        let groq = StubProvider(id: .groq, outcomes: [.success(StubResponse.answer)])

        let answer = try await service([claude, groq]).answer(question: "How am I doing?", inventory: inventory)

        #expect(answer.answer == "Your setup is fine.")
        #expect(claude.calls == 0)
        #expect(groq.calls == 1)
    }

    // MARK: Structured features

    @Test("Purchase advice decodes into its typed shape")
    func purchaseAdviceDecodes() async throws {
        let claude = StubProvider(id: .claude, outcomes: [.success(StubResponse.advice)])

        let advice = try await service([claude]).purchaseAdvice(for: "An iPad Pro", inventory: inventory)

        #expect(advice.verdict == .notNeeded)
        #expect(advice.fit == .excellent)
        #expect(advice.worthItIf.count == 1)
    }

    @Test("A fabricated item reference never reaches the interface")
    func fabricatedReferencesAreStripped() async throws {
        // The model names one real item and one it invented. Only the real one
        // survives, because only the real one was in the context it was sent.
        let real = inventory[0].id
        let invented = UUID()
        let claude = StubProvider(id: .claude, outcomes: [
            .success(StubResponse.answer(referencing: [real, invented]))
        ])

        let answer = try await service([claude]).answer(question: "What overlaps?", inventory: inventory)

        #expect(answer.relatedGearIDs == [real])
    }

    // MARK: Transcript

    @Test("The developer transcript records which provider answered")
    func transcriptRecordsProvider() async throws {
        let claude = StubProvider(id: .claude, outcomes: [.failure(.network(.claude))])
        let groq = StubProvider(id: .groq, outcomes: [.success(StubResponse.answer)])
        let service = service([claude, groq])

        _ = try await service.answer(question: "How am I doing?", inventory: inventory)

        #expect(service.lastTranscript?.providerUsed == .groq)
        #expect(service.status[.groq] == .available)
        #expect(service.status[.claude] == .unavailable)
    }
}
