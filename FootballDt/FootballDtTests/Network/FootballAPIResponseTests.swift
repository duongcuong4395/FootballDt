//
//  FootballAPIResponseTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@Suite("Nhận ra lỗi trong body của API")
struct FootballAPIResponseTests {
    
    @Test("Body báo lỗi không được coi là dữ liệu rỗng", arguments: [
        (#"{"message": "You reached your request limit.", "errorCode": 429}"#, 429),
        (#"{"message": "The resource is restricted.", "errorCode": 403}"#, 403),
        (#"{"message": "The resource does not exist.", "error": 404}"#, 404)
    ])
    func errorBody(json: String, expectedCode: Int) {
        #expect {
            // DTO này toàn trường optional, nên tự nó decode được body lỗi
            _ = try decode(FootballAPIResponse<GetAllCompetitionAPIResponse>.self, json)
        } throws: { error in
            guard case FootballAPIError.server(let code, let message) = error else { return false }
            return code == expectedCode && message?.isEmpty == false
        }
    }
    
    @Test("Body dữ liệu vẫn decode bình thường")
    func dataBody() throws {
        let response = try decode(
            FootballAPIResponse<GetAllCompetitionAPIResponse>.self
            , #"{"count": 1, "competitions": [{"id": 2021, "name": "Premier League", "code": "PL"}]}"#
        )
        #expect(response.value.competitions?.map(\.code) == ["PL"])
    }
    
    @Test("Chỉ lỗi mạng và lỗi phía server mới là tạm thời")
    func temporaryErrors() {
        #expect(FootballAPIError.network("offline").isTemporary)
        #expect(FootballAPIError.unavailable.isTemporary)
        #expect(FootballAPIError.server(code: 500, message: nil).isTemporary)
        #expect(!FootballAPIError.server(code: 429, message: nil).isTemporary)
        #expect(!FootballAPIError.server(code: nil, message: "?").isTemporary)
        #expect(!FootballAPIError.invalidData.isTemporary)
    }
    
    @Test("Người dùng thấy lời nhắn của server, hoặc mã lỗi nếu không có lời nhắn")
    func errorDescription() {
        #expect(FootballAPIError.server(code: 429, message: "Wait 30 seconds.").localizedDescription == "Wait 30 seconds.")
        #expect(FootballAPIError.server(code: 403, message: "").localizedDescription.contains("403"))
    }
}
