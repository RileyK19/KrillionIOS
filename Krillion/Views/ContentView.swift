//
//  ContentView.swift
//  Krillion
//
//  Created by Riley Koo on 11/27/26.
//

import SwiftUI

// MARK: - Main view

struct ContentView: View {
    @StateObject private var vm = GameViewModel()
    @FocusState private var answerFocused: Bool
    @State private var revealPrompt: RevealPrompt?
    
    private var totalFraction: Double { Depth.fraction(vm.totalScore) }

    var body: some View {
        NavigationStack {
            Group {
                if let today = vm.today {
                    gameScreen(today)
                } else if vm.isLoading {
                    ProgressView("Loading today's dive…")
                } else {
                    VStack(spacing: 12) {
                        Text(vm.errorMessage ?? "Couldn't load today's prompts.")
                            .multilineTextAlignment(.center)
                        Button("Retry") { Task { await vm.load() } }
                    }
                    .padding()
                }
            }
//            .navigationTitle("Krillion")
            .background(background.ignoresSafeArea())
            .autocorrectionDisabled()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    ZStack {
                        Text("Krillion")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(.red)
                            .opacity(0.75)
                            .offset(x: 2.5, y: 2.5)

                        Text("Krillion")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(.cyan)
                            .opacity(0.75)
                            .offset(x: -2.5, y: -2.5)

                        Text("Krillion")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                    }
                }

                #if DEBUG
                ToolbarItem(placement: .topBarTrailing) {
                    Button { vm.resetForTesting() } label: {
                        Label("Reset", systemImage: "arrow.counterclockwise")
                    }
                }
                #endif
            }
        }
        .preferredColorScheme(.dark)
        .sheet(item: $revealPrompt) { rp in
            AnswersSheet(prompt: rp, yourAnswer: vm.results[rp.id]?.answer)
        }
        .task { await vm.load() }
        // Check for the daily reset every few seconds (separate from the 1s countdown render).
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                await vm.reloadIfExpired()
            }
        }
    }

    /// Screen background gets darker the deeper you've gone.
    private var background: some View {
        LinearGradient(
            colors: [Depth.color(at: totalFraction * 0.6), Depth.color(at: min(totalFraction + 0.4, 1))],
            startPoint: .top, endPoint: .bottom
        )
        .animation(.easeInOut(duration: 1.0), value: vm.totalScore)
    }

    private func gameScreen(_ today: TodayResponse) -> some View {
        let answered = vm.answeredInOrder

        return VStack(spacing: 0) {
            // Pinned so you can watch the line drop when you submit.
            DepthGauge(
                scores: answered.map { $0.score ?? 0 },
                tiers: answered.map { $0.tier },
                slots: today.prompts.count
            )
            .frame(height: 170)
            .padding(.horizontal)
            .padding(.bottom, 8)

            ScrollViewReader { proxy in
                gameList(today)
                    // Prompt revealed -> scroll it into view.
                    .onChange(of: vm.revealedKey) { _, newValue in
                        guard newValue != nil, let prompt = vm.currentPrompt else { return }
                        scroll(proxy, to: prompt.id)
                    }
                    // Answer landed -> scroll down to the Next button.
                    .onChange(of: vm.results.count) { _, _ in
                        scroll(proxy, to: vm.currentPrompt == nil ? "done" : "next")
                        if vm.currentPrompt == nil { Task { await vm.finishDay() } }
                    }
            }
        }
        .task(id: vm.currentPrompt == nil) {
            if vm.currentPrompt == nil {
                await vm.finishDay()
                await vm.loadReveal()
            }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: String) {
        DispatchQueue.main.async {
            withAnimation(.easeInOut) { proxy.scrollTo(id, anchor: .center) }
        }
    }

    private func gameList(_ today: TodayResponse) -> some View {
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Day \(today.dayNumber)").font(.headline)
                        HStack(spacing: 4) {
                            Text("Next dive in")
                            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                                Text(Self.countdown(to: today.resetsAt, now: ctx.date))
                                    .monospacedDigit()
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(vm.totalScore) pts").font(.title3.bold())
                }
            }
            .listRowBackground(Color.white.opacity(0.06))

            Section("Prompts") {
                // Answered prompts, plus the current one only after you've tapped Next.
                ForEach(today.prompts.filter {
                    vm.results[$0.id] != nil || ($0 == vm.currentPrompt && vm.isCurrentRevealed)
                }) { prompt in
                    promptRow(prompt)
                }
            }
            .listRowBackground(Color.white.opacity(0.06))

            if vm.currentPrompt != nil && !vm.isCurrentRevealed {
                Section {
                    Button {
                        vm.startNext()
                    } label: {
                        Text(vm.results.isEmpty ? "Start dive" : "Next")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .id("next")
                }
                .listRowBackground(Color.clear)
            } else if vm.currentPrompt == nil {
                Section {
                    if let summary = vm.summary {
                        ResultsCard(score: vm.totalScore, summary: summary)
                    } else {
                        ProgressView("Tallying your dive…")
                    }
                    Text(vm.reveal == nil ? "Loading answers…" : "Tap a prompt above to see other answers")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .id("done")
                }
                .listRowBackground(Color.white.opacity(0.06))
            }

            if let error = vm.errorMessage {
                Section { Text(error).foregroundStyle(.red) }
                    .listRowBackground(Color.white.opacity(0.06))
            }
        }
        .scrollContentBackground(.hidden)
        .refreshable { await vm.load() }
    }

    @ViewBuilder
    private func promptRow(_ prompt: TodayResponse.Prompt) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(prompt.text)

            if let result = vm.results[prompt.id] {
                HStack {
                    TierBadge(tier: result.tier)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.answer ?? "").bold()
                        Text(result.tier == "timeout" ? "Time's up" : (result.tier ?? "").capitalized)
                            .font(.caption)
                            .foregroundStyle(TierStyle.color(result.tier))
                    }
                    Spacer()
                    Text("+\(result.score ?? 0)").bold()
                }
            } else if prompt == vm.currentPrompt {
                AnswerTimer(deadline: vm.deadline)
                if let fix = vm.correctionSuggestion, fix == vm.answer {
                    Text("Did you mean “\(fix)”? Submit again to confirm.")
                        .font(.footnote)
                        .foregroundStyle(.yellow)
                }
                HStack {
                    TextField("Your answer", text: $vm.answer)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.send)
                        .focused($answerFocused)
                        .onSubmit { Task { await vm.submit() } }
                        .onAppear {
                            // Small delay: the row is still being inserted into the List when onAppear fires.
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                answerFocused = true
                            }
                        }
                    Button("Submit") { Task { await vm.submit() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(vm.isSubmitting)
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            guard vm.currentPrompt == nil,
                  let rp = vm.reveal?.prompts.first(where: { $0.id == prompt.id }) else { return }
            revealPrompt = rp
        }
    }

    static func countdown(to date: Date, now: Date) -> String {
        let s = max(0, Int(date.timeIntervalSince(now)))
        return String(format: "%02d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }
}
