//
//  AppUtility.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

import Foundation

class AppUtility {
    // Values come from Config/App.xcconfig, which includes the central
    // personal projects/Config/Secrets.xcconfig; Info.plist holds only $(VAR) references.
    static let envDict = Bundle.main.infoDictionary?["LSEnvironment"] as? [String: String] ?? [:]
    static let FootballDtBaseURL = envDict["BaseURL_FootballDt"] ?? "https://api.football-data.org/v4"
    static let AuthTK: String = {
        guard let token = envDict["AuthTK"], !token.isEmpty, !token.hasPrefix("$(") else {
            assertionFailure("FOOTBALLDT_FOOTBALL_DATA_TOKEN is missing: create personal projects/Config/Secrets.xcconfig")
            return ""
        }
        return token
    }()
}

import SwiftUI
extension Color {
    static func backgroundColor(for scheme: ColorScheme, color: Color = .white) -> Color {
        color.opacity(scheme == .dark ? 0.5 : 1)
    }
}
enum DateParser {

    private static let isoFormatterWithFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    private static let dateOnlyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// Hợp đồng HLV chỉ có năm và tháng, ví dụ "2026-07"
    private static let yearMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    static func parse(_ raw: String) -> Date? {

        if let date = isoFormatterWithFraction.date(from: raw) {
            return date
        }

        if let date = isoFormatter.date(from: raw) {
            return date
        }

        if let date = dateOnlyFormatter.date(from: raw) {
            return date
        }

        if let date = yearMonthFormatter.date(from: raw) {
            return date
        }

        return nil
    }

    static func format(_ date: Date, to format: String) -> String {
        let f = DateFormatter()
        f.dateFormat = format
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: date)
    }

    static func convert(_ raw: String, to format: String) -> String {
        guard let date = parse(raw) else { return "" }
        return self.format(date, to: format)
    }
}

