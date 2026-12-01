//
//  GameViewModel.swift
//  Krillion
//
//  Created by Riley Koo on 11/27/26.
//

import Combine
import Foundation
import SwiftUI

@MainActor
final class GameViewModel: ObservableObject {
    /// Seconds allowed per prompt (matches the real site).
    static let answerTimeLimit: TimeInterval = 25

    @Published var today: TodayResponse?
    @Published var results: [String: SubmitResponse] = [:]   // promptId -> result
    @Published var answer = ""
    @Published var isLoading = false
    @Published var isSubmitting = false
    @Published var errorMessage: String?
    @Published var correctionSuggestion: String?              // e.g. "dragonfruit" -> "Dragon fruit"
    @Published var deadline: Date?                            // when the current prompt times out
    @Published var revealedKey: String?                       // set when you tap Next/Start
    @Published var summary: CompleteResponse?
    @Published var reveal: RevealResponse?

    private let api = KrillionAPI()
    private let defaults = UserDefaults.standard

    private var timerTask: Task<Void, Never>?
    private var lastExpiryReload = Date.distantPast

    // MARK: Identity (anonymous, no account)

    /// Generated once and kept. The site's own anonymous ID is a lowercase UUID.
    private var playerId: String {
        if let id = defaults.string(forKey: "playerId") { return id }
        let id = UUID().uuidString.lowercased()
        defaults.set(id, forKey: "playerId")
        return id
    }

    /// One runId per daily attempt. ASSUMPTION: the site reuses it across all 7 prompts.
    private func runId(for date: String) -> String {
        let key = "runId-\(date)"
        if let id = defaults.string(forKey: key) { return id }
        let id = UUID().uuidString.lowercased()
        defaults.set(id, forKey: key)
        return id
    }

    // MARK: Derived state

    var currentPrompt: TodayResponse.Prompt? {
        today?.prompts.first { results[$0.id] == nil }
    }

    /// Date-qualified, because prompt ids (p1...p7) repeat every day.
    private var currentKey: String? {
        guard let today, let prompt = currentPrompt else { return nil }
        return "\(today.date)-\(prompt.id)"
    }

    /// True once you've tapped Next/Start for the current prompt (prompt visible, clock running).
    var isCurrentRevealed: Bool {
        currentKey != nil && revealedKey == currentKey
    }

    var totalScore: Int {
        results.values.compactMap(\.score).reduce(0, +)
    }

    /// Answered results in prompt order (drives the depth gauge).
    var answeredInOrder: [SubmitResponse] {
        today?.prompts.compactMap { results[$0.id] } ?? []
    }

    // MARK: Loading

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let t = try await api.today()
            today = t
            results = loadResults(date: t.date)
            errorMessage = nil
            syncTimer()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Called periodically; refetches once the daily reset time has passed.
    func reloadIfExpired() async {
        guard let today, Date() >= today.resetsAt, !isLoading,
              Date().timeIntervalSince(lastExpiryReload) > 15 else { return }
        lastExpiryReload = Date()
        await load()
    }

    // MARK: Next / Start

    /// Reveals the current prompt and starts its clock.
    func startNext() {
        guard let key = currentKey, let prompt = currentPrompt else { return }
        answer = ""
        correctionSuggestion = nil
        errorMessage = nil
        revealedKey = key
        startTimer(for: prompt.id)
    }

    // MARK: Answering

    func submit() async {
        guard let today, let prompt = currentPrompt, isCurrentRevealed else { return }
        let trimmed = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        isSubmitting = true
        defer { isSubmitting = false }

        // Second tap on a suggested correction = confirm it (no more previewing).
        let confirmingCorrection = (trimmed == correctionSuggestion)

        let body = SubmitRequest(
            date: today.date,
            promptId: prompt.id,
            answer: trimmed,
            playerId: playerId,
            runId: runId(for: today.date),
            previewCorrection: !confirmingCorrection   // ASSUMPTION: false on the confirm step
        )

        do {
            let response = try await api.submit(body)
            if response.accepted == true {
                correctionSuggestion = nil
                results[prompt.id] = response
                saveResults(date: today.date)
                answer = ""
                errorMessage = nil
                syncTimer()           // stops the clock; next prompt waits for Next
            } else if let fix = response.correction, !fix.isEmpty {
                // Not submitted yet: show the suggestion and wait for a second tap.
                correctionSuggestion = fix
                answer = fix
                errorMessage = nil
            } else {
                errorMessage = "The server didn't accept that answer."
                timeOutIfExpired(prompt.id)
            }
        } catch {
            errorMessage = error.localizedDescription
            timeOutIfExpired(prompt.id)
        }
    }

    // MARK: Per-prompt timer

    /// Clock only runs for a revealed prompt. A new, unrevealed prompt waits for Next.
    private func syncTimer() {
        if currentKey == nil || revealedKey != currentKey {
            stopTimer()
        }
    }

    private func startTimer(for promptId: String) {
        timerTask?.cancel()
        deadline = Date().addingTimeInterval(Self.answerTimeLimit)
        timerTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.answerTimeLimit))
            guard !Task.isCancelled else { return }
            await self?.timeUp(promptId: promptId)
        }
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
        deadline = nil
        revealedKey = nil
    }

    /// Time ran out: submit whatever is typed, otherwise record a zero-point timeout.
    private func timeUp(promptId: String) async {
        guard currentPrompt?.id == promptId, isCurrentRevealed, !isSubmitting else { return }
        if !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            await submit()
            // The site may answer with a spelling fix; accept it rather than scoring 0.
            if currentPrompt?.id == promptId, correctionSuggestion != nil { await submit() }
        }
        if currentPrompt?.id == promptId { recordTimeout(promptId) }
    }

    /// Covers a manual submit that was in flight (or failed) when the clock hit zero.
    private func timeOutIfExpired(_ promptId: String) {
        if let deadline, Date() >= deadline, currentPrompt?.id == promptId {
            recordTimeout(promptId)
        }
    }

    /// Local only: nothing is sent to the server for a timeout.
    private func recordTimeout(_ promptId: String) {
        guard let today else { return }
        results[promptId] = SubmitResponse(accepted: false, answer: "—", tier: "timeout",
                                           score: 0, receipt: nil)
        saveResults(date: today.date)
        answer = ""
        correctionSuggestion = nil
        errorMessage = nil
        syncTimer()
    }

    // MARK: Local persistence (no account sync in v1)

    private func resultsKey(_ date: String) -> String { "results-\(date)" }

    private func loadResults(date: String) -> [String: SubmitResponse] {
        guard let data = defaults.data(forKey: resultsKey(date)),
              let decoded = try? JSONDecoder().decode([String: SubmitResponse].self, from: data)
        else { return [:] }
        return decoded
    }

    private func saveResults(date: String) {
        if let data = try? JSONEncoder().encode(results) {
            defaults.set(data, forKey: resultsKey(date))
        }
    }

    /// Posts the finished day once, then keeps the response on the device.
    func finishDay() async {
        guard let today, currentPrompt == nil, summary == nil else { return }

        let key = "complete-\(today.date)"
        if let data = defaults.data(forKey: key),
           let saved = try? JSONDecoder().decode(CompleteResponse.self, from: data) {
            summary = saved          // already posted earlier; don't post again
            return
        }

        let body = CompleteRequest(
            date: today.date,
            playerId: playerId,
            runId: runId(for: today.date),
            score: totalScore,
            receipts: today.prompts.compactMap { results[$0.id]?.receipt },
            record: true             // matches the site; see note below
        )
        do {
            let response = try await api.complete(body)
            summary = response
            if let data = try? JSONEncoder().encode(response) { defaults.set(data, forKey: key) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Only after the day is finished, same as the site.
    func loadReveal() async {
        guard let today, currentPrompt == nil else { return }
        do { reveal = try await api.reveal(date: today.date) }
        catch { errorMessage = error.localizedDescription }
    }
    
    #if DEBUG
    /// Wipes today's local progress so you can replay the day.
    /// newPlayer: also generates a new playerId, so the server treats you as a different player.
    func resetForTesting(newPlayer: Bool = true) {
        guard let today else { return }
        stopTimer()
        results = [:]
        answer = ""
        correctionSuggestion = nil
        errorMessage = nil
        defaults.removeObject(forKey: resultsKey(today.date))
        defaults.removeObject(forKey: "runId-\(today.date)")
        if newPlayer { defaults.removeObject(forKey: "playerId") }  // regenerated on next use
    }
    #endif
}
