//
//  KrillionAPI.swift
//  Krillion
//
//  Created by Riley Koo on 11/27/26.
//


import Foundation

/// Thin client for the two endpoints seen in the site's network traffic.
/// Unofficial and undocumented: paths and shapes may change without notice.
actor KrillionAPI {
    static let baseURL = URL(string: "https://krillion.io")!

    private let session: URLSession = .shared

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        // resetsAt looks like "2026-11-27T05:00:00.000Z" (fractional seconds).
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        d.dateDecodingStrategy = .custom { decoder in
            let s = try decoder.singleValueContainer().decode(String.self)
            if let date = withFraction.date(from: s) ?? plain.date(from: s) { return date }
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Bad date: \(s)"))
        }
        return d
    }()

    func today() async throws -> TodayResponse {
        var req = URLRequest(url: Self.baseURL.appendingPathComponent("api/today"))
        req.httpMethod = "GET"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        return try await send(req)
    }

    func submit(_ body: SubmitRequest) async throws -> SubmitResponse {
        var req = URLRequest(url: Self.baseURL.appendingPathComponent("api/submit"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("https://krillion.io", forHTTPHeaderField: "Origin")
        req.setValue("https://krillion.io/", forHTTPHeaderField: "Referer")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        req.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        req.httpBody = try JSONEncoder().encode(body)
        return try await send(req)
    }

    private func send<T: Decodable>(_ req: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: req)
        let text = String(data: data, encoding: .utf8) ?? "<non-utf8>"
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw APIError.badStatus(http.statusCode, String(text.prefix(300)))
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding(String(text.prefix(300)))
        }
    }
    
    func complete(_ body: CompleteRequest) async throws -> CompleteResponse {
        var req = URLRequest(url: Self.baseURL.appendingPathComponent("api/today/complete"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = try JSONEncoder().encode(body)
        return try await send(req)
    }

    func reveal(date: String) async throws -> RevealResponse {
        var comps = URLComponents(url: Self.baseURL.appendingPathComponent("api/reveal"),
                                  resolvingAgainstBaseURL: false)!
        comps.queryItems = [URLQueryItem(name: "date", value: date)]
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "GET"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        return try await send(req)
    }
}
