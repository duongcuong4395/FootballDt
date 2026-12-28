//
//  FootballAPIClientTests.swift
//  FootballDtTests
//

import Alamofire
import Foundation
import Networking
import Testing
@testable import FootballDt

/// Chạy qua tầng mạng thật, nhưng đọc file trên máy thay vì gọi server
@Suite("Gọi API qua cache")
struct FootballAPIClientTests {
    
    private struct Payload: Decodable, Equatable {
        var id: Int?
    }
    
    private struct FileEndpoint: HttpRouter {
        typealias ResponseType = FootballAPIResponse<Payload>
        
        let folder: URL
        var path = "response.json"
        var queryParameters: [String: Any]?
        
        var baseURL: String { folder.absoluteString }
    }
    
    private struct Client: FootballAPIClient {
        let cache = FootballResponseCache()
        let folder: URL
        
        init() throws {
            folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        
        func serverReplies(_ body: String) throws {
            try Data(body.utf8).write(to: folder.appendingPathComponent("response.json"))
        }
        
        func load(path: String = "response.json", query: [String: Any]? = nil) async throws -> Payload {
            try await fetch(FileEndpoint(folder: folder, path: path, queryParameters: query), cachedAs: .matches)
        }
    }
    
    @Test("Gọi lại cùng endpoint thì lấy từ cache, khác query thì gọi mới")
    func caching() async throws {
        let client = try Client()
        let query: [String: Any] = Dictionary(uniqueKeysWithValues: (0..<20).map { ("param\($0)", $0) })
        
        // Cùng nội dung nhưng khác dung lượng, nên dictionary duyệt theo thứ tự khác
        var reordered = [String: Any](minimumCapacity: 500)
        reordered.merge(query) { $1 }
        #expect(Array(reordered.keys) != Array(query.keys))
        
        try client.serverReplies(#"{"id": 1}"#)
        #expect(try await client.load(query: query).id == 1)
        
        try client.serverReplies(#"{"id": 2}"#)
        #expect(try await client.load(query: reordered).id == 1)
        #expect(try await client.load(query: ["season": 2025]).id == 2)
    }
    
    @Test("Lỗi không được lưu, nên Retry lấy được dữ liệu mới")
    func errorsAreNotCached() async throws {
        let client = try Client()
        try client.serverReplies(#"{"message": "Wait", "errorCode": 429}"#)
        await #expect(throws: FootballAPIError.self) { try await client.load() }
        
        try client.serverReplies(#"{"id": 1}"#)
        #expect(try await client.load().id == 1)
    }
    
    @Test("Phân loại đúng lỗi của server, trang HTML, dữ liệu sai kiểu và lỗi mạng")
    func errorKinds() async throws {
        let client = try Client()
        
        func failure(path: String = "response.json") async -> FootballAPIError? {
            do {
                _ = try await client.load(path: path)
                return nil
            } catch {
                return error as? FootballAPIError
            }
        }
        
        try client.serverReplies(#"{"message": "Wait", "errorCode": 429}"#)
        guard case .server(code: 429, message: "Wait") = await failure() else { Issue.record("429"); return }
        
        try client.serverReplies("<html>502 Bad Gateway</html>")
        guard case .unavailable = await failure() else { Issue.record("HTML"); return }
        
        try client.serverReplies(#"{"id": "một"}"#)
        guard case .invalidData = await failure() else { Issue.record("sai kiểu"); return }
        
        guard case .network = await failure(path: "missing.json") else { Issue.record("mạng"); return }
    }
}
