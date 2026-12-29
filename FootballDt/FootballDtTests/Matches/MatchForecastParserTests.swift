//
//  MatchForecastParserTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@Suite("Đọc dự đoán từ bài phân tích AI")
struct MatchForecastParserTests {
    
    private let parser = MatchForecastParser(homeNames: ["Arsenal FC", "Arsenal"], awayNames: ["FC Schalke 04", "Schalke 04"])
    
    private func expect(
        _ markdown: String
        , _ outcome: MatchOutcome
        , _ home: Int?
        , _ away: Int?
        , sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let prediction = parser.prediction(from: markdown)
        #expect(prediction?.outcome == outcome, sourceLocation: sourceLocation)
        #expect(prediction?.predictedScore?.home == home, sourceLocation: sourceLocation)
        #expect(prediction?.predictedScore?.away == away, sourceLocation: sourceLocation)
    }
    
    @Test("Đọc tỷ số ở các kiểu viết thường gặp")
    func scores() {
        expect("**Tỷ số dự đoán:** 2-1", .homeWin, 2, 1)
        expect("Tỉ số dự đoán: Arsenal 1 – 1 Schalke 04", .draw, 1, 1)
        expect("- Tỷ số: 0 - 2", .awayWin, 0, 2)
    }
    
    @Test("Đội khách viết trước thì đảo lại đúng sân")
    func awayTeamFirst() {
        expect("Tỷ số dự đoán: Schalke 04 1 - 2 Arsenal", .homeWin, 2, 1)
        expect("Tỷ số dự đoán: Schalke 04 thắng 2 - 1", .awayWin, 1, 2)
    }
    
    @Test("Chỉ có kết quả, không có tỷ số")
    func outcomeOnly() {
        expect("Kết quả: Arsenal thắng", .homeWin, nil, nil)
        expect("Kết quả: Schalke 04 thắng", .awayWin, nil, nil)
        expect("Kết quả: Hòa", .draw, nil, nil)
    }
    
    @Test("Tỷ số trái với kết quả thì chỉ giữ kết quả")
    func contradiction() {
        expect("Kết quả: Arsenal thắng\nTỷ số dự đoán: 0 - 2", .homeWin, nil, nil)
    }
    
    @Test("Ưu tiên mục Dự đoán, bỏ qua kịch bản thay thế")
    func alternativeScenario() {
        expect("""
        ## Dự đoán
        Tỷ số dự đoán: 2 - 0
        ## Kịch bản thay thế
        Tỷ số dự đoán: 1 - 1
        """, .homeWin, 2, 0)
        
        // Mục Dự đoán không ghi tỷ số thì cũng không lấy tỷ số của mục sau
        expect("""
        ## Dự đoán
        Kết quả: Arsenal thắng
        ## Kịch bản thay thế
        Tỷ số dự đoán: 3 - 1
        """, .homeWin, nil, nil)
    }
    
    @Test("Đọc được bài tiếng Anh")
    func english() {
        expect("**Predicted Score:** 2-1", .homeWin, 2, 1)
        expect("Score prediction: Arsenal 1 – 1 Schalke 04", .draw, 1, 1)
        expect("- Final score: 0 - 2", .awayWin, 0, 2)
        expect("Predicted score: Schalke 04 1 - 2 Arsenal", .homeWin, 2, 1)
        expect("Predicted score: Schalke 04 to win 2 - 1", .awayWin, 1, 2)
        
        expect("**Result:** Home win", .homeWin, nil, nil)
        expect("Result: Away win", .awayWin, nil, nil)
        expect("Outcome: Draw", .draw, nil, nil)
        expect("Prediction: Arsenal beat Schalke 04", .homeWin, nil, nil)
        expect("Result: Victory for Schalke 04", .awayWin, nil, nil)
        expect("Result: Home win\nPredicted score: 0 - 2", .homeWin, nil, nil)
        
        expect("""
        # Football Match Analysis
        ### 3. 🎲 Detailed Prediction
        #### Predicted Result:
        - **Result:** Home win
        - **Predicted Score:** 2-0
        ### 4. ⚠️ Risks & Variables
        - Predicted score if a player is sent off: 1-1
        """, .homeWin, 2, 0)
    }
    
    @Test("Đội không thắng thì không tính là thắng", arguments: [
        "Result: Arsenal will not win", "Result: Arsenal won't win", "Kết quả: Arsenal không thắng"
    ])
    func negated(markdown: String) {
        #expect(parser.prediction(from: markdown) == nil)
    }
    
    @Test("Không có dòng dự đoán thì không đoán bừa", arguments: [
        ""
        , "Lần gặp trước Arsenal thắng 3 - 0."
        , "Trận đấu diễn ra ngày 26-12-2026."
        , "In their last meeting Arsenal won 3 - 0."
    ])
    func noPrediction(markdown: String) {
        #expect(parser.prediction(from: markdown) == nil)
    }
}
