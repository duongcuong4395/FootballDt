//
//  Accessibility.swift
//  FootballDt
//

import SwiftUI

extension View {
    /// Biến view thành nút để VoiceOver, Voice Control và bàn phím nhận ra, giữ nguyên giao diện.
    /// Không có `action` thì view giữ nguyên, không thành nút.
    @ViewBuilder
    func asButton(_ action: (() -> Void)?) -> some View {
        if let action {
            Button(action: action) { self }
                .buttonStyle(.plain)
        } else {
            self
        }
    }
}

// MARK: - Câu VoiceOver đọc cho cả dòng, thay vì từng ô rời

extension Match {
    /// Ví dụ "Arsenal 2, Chelsea 1, 19:00 21/08/2026"
    var accessibilityText: String {
        let teams = if let home = score.fullTime.home, let away = score.fullTime.away {
            "\(homeTeam.displayName) \(home), \(awayTeam.displayName) \(away)"
        } else {
            String(localized: "\(homeTeam.displayName) versus \(awayTeam.displayName)")
        }
        return "\(teams), \(eventTime)"
    }
}

extension Rank {
    var accessibilityText: String {
        String(localized: "\(position), \(team.displayName), points \(points), won \(won), drawn \(draw), lost \(lost)")
    }
}

extension Scorer {
    var accessibilityText: String {
        let details = [player.name, player.nationality, player.section.localizedPosition, team.displayName].filter { !$0.isEmpty }
        let counts = String(localized: "goals \(goals), assists \(assists ?? 0), penalties \(penalties ?? 0)")
        return (details + [counts]).joined(separator: ", ")
    }
}

extension Coach {
    var accessibilityText: String {
        guard hasName else { return String(localized: "No coach information") }
        return [
            name ?? ""
            , nationality ?? ""
            , birthDate.isEmpty ? "" : String(localized: "born \(birthDate)")
            , contractPeriod.isEmpty ? "" : String(localized: "contract \(contractPeriod)")
        ].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}
