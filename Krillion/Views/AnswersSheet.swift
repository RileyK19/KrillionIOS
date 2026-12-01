//
//  AnswersSheet.swift
//  Krillion
//
//  Created by Riley Koo on 11/27/26.
//

import SwiftUI

struct AnswersSheet: View {
    let prompt: RevealPrompt
    let yourAnswer: String?

    @State private var query = ""
    @State private var rareFirst = false
    @Environment(\.dismiss) private var dismiss

    private let limit = 300

    private var shown: [RevealAnswer] {
        let q = query.lowercased()
        let matches = prompt.answers.filter { a in
            q.isEmpty
                || a.answer.lowercased().contains(q)
                || (a.aliases ?? []).contains { $0.lowercased().contains(q) }
        }
        let sorted = matches.sorted {
            $0.score == $1.score ? $0.answer < $1.answer
                                 : (rareFirst ? $0.score > $1.score : $0.score < $1.score)
        }
        return Array(sorted.prefix(limit))
    }

    private func isYours(_ a: RevealAnswer) -> Bool {
        guard let mine = yourAnswer?.lowercased() else { return false }
        return a.answer.lowercased() == mine
            || (a.aliases ?? []).contains { $0.lowercased() == mine }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Order", selection: $rareFirst) {
                        Text("Common first").tag(false)
                        Text("Rarest first").tag(true)
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text(prompt.text).textCase(nil)
                }

                Section("\(prompt.answers.count.formatted()) answers" + (query.isEmpty ? " (showing \(limit))" : "")) {
                    ForEach(shown, id: \.self) { a in
                        HStack(alignment: .top) {
                            Circle().fill(TierStyle.color(a.tier)).frame(width: 10, height: 10).padding(.top, 6)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(a.answer).bold(isYours(a))
                                if let quip = a.quip {
                                    Text(quip).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if isYours(a) { Text("you").font(.caption).foregroundStyle(.orange) }
                            Text("\(a.score)").monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Search answers")
            .navigationTitle("Answers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }
}
