//
//  AIErrorMessage.swift
//  FootballDt
//

import AIManageKit
import Foundation

extension Error {
    /// Nội dung lỗi AI theo ngôn ngữ của app. `AIManageKit` chỉ có tiếng Anh.
    var aiMessage: String {
        (self as? AIError)?.message ?? localizedDescription
    }
}

private extension AIError {
    var message: String {
        switch self {
        case .invalidAPIKey:
            String(localized: "API key is invalid. Please check your key.")
        case .keyNotFound:
            String(localized: "API key not found. Please add a valid key.")
        case .keyValidationFailed(let reason):
            String(localized: "Key validation failed: \(reason)")
        case .requestFailed(let reason):
            String(localized: "Request failed: \(reason)")
        case .timeout:
            String(localized: "Request timeout. Please try again.")
        case .rateLimitExceeded:
            // Gemini tính hạn mức riêng cho từng model
            String(localized: "Rate limit exceeded. Please wait and try again, or choose another model in Configuration.")
        case .contentFiltered:
            String(localized: "Content filtered by safety settings.")
        case .networkError(let reason):
            String(localized: "Network error: \(reason)")
        case .storageError(let reason):
            String(localized: "Storage error: \(reason)")
        case .cancelled:
            String(localized: "Request was cancelled.")
        case .unknown(let reason):
            String(localized: "Unknown error: \(reason)")
        }
    }
}
