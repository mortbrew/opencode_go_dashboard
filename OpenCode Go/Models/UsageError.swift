//
//  UsageError.swift
//  OpenCode Go
//
//  Every failure the usage screen can show, with readable copy for each.
//

import Foundation

enum UsageError: Error, Equatable {
    /// No OPENCODE_API_KEY in the keychain yet.
    case missingKey
    /// HTTP 401 — {"type":"error","error":{"type":"AuthError","message":"Unauthorized"}}
    case unauthorized
    /// HTTP 403 — {"type":"error","error":{"type":"EntitlementError", … }}
    case notEntitled
    /// Any other unexpected status code.
    case http(Int)
    /// A body this app could not read.
    case decoding
    /// No network, timeout, host unreachable.
    case offline
    /// Anything else from the URL loading system.
    case transport(String)

    /// Errors that must replace the dashboard even when older numbers are cached.
    var isBlocking: Bool {
        switch self {
        case .missingKey, .unauthorized, .notEntitled:
            return true
        case .http(_), .decoding, .offline, .transport(_):
            return false
        }
    }

    /// One line for the failed-refresh log.
    var failureReason: String {
        switch self {
        case .missingKey: return "no key"
        case .unauthorized: return "401"
        case .notEntitled: return "403"
        case .http(let code): return "http \(code)"
        case .decoding: return "unreadable response"
        case .offline: return "offline"
        case .transport(_): return "request failed"
        }
    }

    /// One line for the settings sheet's key test.
    var testDescription: String {
        switch self {
        case .missingKey: return "no key · add one first"
        case .unauthorized: return "401 auth error · key rejected"
        case .notEntitled: return "403 entitlement · no Go subscription"
        case .http(let code): return "http \(code) · unexpected response"
        case .decoding: return "unreadable response · the API shape may have changed"
        case .offline: return "offline · no connection to opencode.ai"
        case .transport(let message): return "failed · \(message)"
        }
    }

    /// Copy for the full screen explanation.
    var presentation: ErrorPresentation {
        switch self {
        case .missingKey:
            return ErrorPresentation(
                symbol: "key.fill",
                title: "API key required",
                message: "OpenCode Go reads your subscription usage with a personal API key. There is no key in this app yet.",
                steps: [
                    "Create a personal API key (oc_sk_…) at console.opencode.ai under Account > Personal API keys — or use a Go Teams service account key.",
                    "Register it here as OPENCODE_API_KEY.",
                    "Its workspace needs an active Go or Go Plus subscription."
                ],
                linkTitle: "open console.opencode.ai",
                linkURL: URL(string: "https://opencode.ai/console")
            )

        case .unauthorized:
            return ErrorPresentation(
                symbol: "lock.fill",
                title: "Key rejected",
                message: "opencode.ai answered 401 AuthError: Unauthorized. The key was not accepted, so no usage could be read.",
                steps: [
                    "The key may have been revoked, rotated or deleted. Create a new personal API key at console.opencode.ai under Account > Personal API keys.",
                    "Replace OPENCODE_API_KEY with the new key (it starts with oc_sk_).",
                    "Tap retry — the numbers appear right away."
                ],
                linkTitle: "open console.opencode.ai",
                linkURL: URL(string: "https://opencode.ai/console")
            )

        case .notEntitled:
            return ErrorPresentation(
                symbol: "creditcard",
                title: "No Go subscription",
                message: "opencode.ai answered 403 EntitlementError: OpenCode Go subscription required. This key's workspace has no active Go plan.",
                steps: [
                    "Use a key from a workspace with an active Go or Go Plus subscription — the personal key of your own account, or a Go Teams service account key.",
                    "If the plan lapsed, restart it at opencode.ai.",
                    "Tap retry after the key is updated."
                ],
                linkTitle: "open opencode.ai",
                linkURL: URL(string: "https://opencode.ai")
            )

        case .offline:
            return ErrorPresentation(
                symbol: "wifi.slash",
                title: "Can't reach opencode.ai",
                message: "The network request failed, so there are no numbers to show yet. The app keeps trying every 10 seconds.",
                steps: [
                    "Check the connection (Wi-Fi or cellular).",
                    "Pull to refresh, or tap retry.",
                    "Usage appears as soon as the request gets through."
                ],
                linkTitle: nil,
                linkURL: nil
            )

        case .http(let code):
            return ErrorPresentation(
                symbol: "exclamationmark.triangle",
                title: "Unexpected response",
                message: "opencode.ai answered HTTP \(code), which this app does not know how to read.",
                steps: [
                    "Tap retry in a moment — this is usually temporary.",
                    "If it keeps happening, check whether the usage endpoint changed."
                ],
                linkTitle: nil,
                linkURL: nil
            )

        case .decoding:
            return ErrorPresentation(
                symbol: "exclamationmark.triangle",
                title: "Unreadable response",
                message: "opencode.ai returned a body this app could not parse into usage windows.",
                steps: [
                    "Tap retry — the API may be mid-change.",
                    "If it persists, the response shape has probably changed."
                ],
                linkTitle: nil,
                linkURL: nil
            )

        case .transport(let message):
            return ErrorPresentation(
                symbol: "exclamationmark.triangle",
                title: "Request failed",
                message: message,
                steps: [
                    "Tap retry to try again now.",
                    "The app also retries on its own every 10 seconds."
                ],
                linkTitle: nil,
                linkURL: nil
            )
        }
    }
}

/// The copy a full screen error shows.
struct ErrorPresentation {
    let symbol: String
    let title: String
    let message: String
    let steps: [String]
    let linkTitle: String?
    let linkURL: URL?
}
