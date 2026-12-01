//
//  Models.swift
//  Krillion
//
//  Created by Riley Koo on 11/27/26.
//

import Foundation

// MARK: - GET /api/today

struct TodayResponse: Codable {
    let date: String          // "2026-11-26"
    let dayNumber: Int        // 134
    let resetsAt: Date        // 2026-11-27T05:00:00.000Z
    let prompts: [Prompt]

    struct Prompt: Codable, Identifiable, Hashable {
        let id: String        // "p1"..."p7"
        let text: String
    }
}

// MARK: - POST /api/submit

struct SubmitRequest: Encodable {
    let date: String
    let promptId: String
    let answer: String
    let playerId: String
    let runId: String
    let previewCorrection: Bool
}

struct SubmitResponse: Codable, Hashable {
    let accepted: Bool?
    let answer: String?       // server-normalized answer, e.g. "qatar" -> "Qatar"
    let tier: String?         // "plankton", "schooler", "rare", ...
    let score: Int?
    let receipt: String?      // signed by server; treat as opaque
    var correction: String? = nil   // set when the server suggests a fix instead of accepting
}

// MARK: - POST /api/today/complete

struct CompleteRequest: Encodable {
    let date: String
    let playerId: String
    let runId: String
    let score: Int
    let receipts: [String]   // ASSUMPTION: the receipt strings from each submit
    let record: Bool
}

struct CompleteResponse: Codable {
    let sample: Int          // total players that day
    let betterThan: Int      // your percentile
    let dist: [Int]          // 20 histogram buckets (assumed evenly spaced over 0...700)
}

// MARK: - GET /api/reveal?date=YYYY-MM-DD

struct RevealResponse: Decodable {
    let date: String
    let prompts: [RevealPrompt]
}

struct RevealPrompt: Decodable, Identifiable {
    let id: String
    let text: String
    let answers: [RevealAnswer]
}

struct RevealAnswer: Decodable, Hashable {
    let answer: String
    let aliases: [String]?
    let tier: String         // plankton, schooler, rare, deepcut, krillion
    let score: Int
    let quip: String?
}

// MARK: - Errors

enum APIError: LocalizedError {
    case badStatus(Int, String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .badStatus(let code, let body): return "Server returned \(code): \(body)"
        case .decoding(let body): return "Couldn't read response: \(body)"
        }
    }
}
