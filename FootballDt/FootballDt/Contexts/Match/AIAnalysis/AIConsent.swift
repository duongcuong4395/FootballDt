//
//  AIConsent.swift
//  FootballDt
//

import SwiftUI

/// Người dùng đã đồng ý gửi thông tin trận cho Gemini hay chưa, lưu trên máy.
struct AIConsentStore {
    /// Tăng số này khi nội dung gửi đi hoặc điều khoản thay đổi, để app hỏi lại
    static let currentVersion = 1
    private static let key = "ai_consent_version"
    
    private let defaults: UserDefaults
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }
    
    var isGranted: Bool { defaults.integer(forKey: Self.key) == Self.currentVersion }
    
    func grant() { defaults.set(Self.currentVersion, forKey: Self.key) }
    
    func revoke() { defaults.removeObject(forKey: Self.key) }
}

/// Màn hỏi đồng ý, hiện trước khi app gửi bất cứ thứ gì cho Gemini
struct AIConsentView: View {
    let onAgree: () -> Void
    let onDecline: () -> Void
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Before you use AI analysis")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                
                Text("The analysis is written by Google Gemini, using your own API key.")
                    .foregroundStyle(.secondary)
                
                VStack(alignment: .leading, spacing: 16) {
                    item("paperplane", "The app sends Google the match you choose: teams, competition, country, kick-off time, round and past meetings.")
                    item("person.crop.circle.badge.xmark", "The app does not add your name, email or location.")
                    item("eye", "With a free API key, Google may use this content to improve its products, and people may review it.")
                    item("exclamationmark.triangle", "AI can be wrong. Use the analysis for reference only.")
                    item("18.circle", "Google requires Gemini API users to be 18 or older.")
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(12)
                
                Link("Gemini API terms", destination: URL(string: "https://ai.google.dev/gemini-api/terms")!)
                    .font(.subheadline)
                
                VStack(spacing: 12) {
                    Button(action: onAgree) {
                        Text("I am 18 or older and I agree")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundStyle(.white)
                            .cornerRadius(10)
                    }
                    
                    Button(action: onDecline) {
                        Text("Not now")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(.secondarySystemGroupedBackground))
                            .foregroundStyle(.blue)
                            .cornerRadius(10)
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
    }
    
    private func item(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(.blue)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
