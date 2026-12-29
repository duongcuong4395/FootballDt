//
//  AppLanguage.swift
//  FootballDt
//

import Foundation

/// Ngôn ngữ iOS đang dùng để hiện app này. Bài phân tích AI viết theo cùng ngôn ngữ.
enum AppLanguage {
    case english
    case vietnamese
    
    static var current: AppLanguage {
        Bundle.main.preferredLocalizations.first == "vi" ? .vietnamese : .english
    }
}

extension String {
    /// Vị trí thi đấu do API gửi về bằng tiếng Anh, ví dụ "Goalkeeper".
    /// Vị trí chưa có bản dịch thì giữ nguyên.
    var localizedPosition: String {
        String(localized: LocalizationValue(self))
    }
}
