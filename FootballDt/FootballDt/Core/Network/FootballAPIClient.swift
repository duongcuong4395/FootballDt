//
//  FootballAPIClient.swift
//  FootballDt
//
//  Created by Macbook on 28/12/26.
//

import Foundation
import Networking

// MARK: - Error

/// Lỗi khi gọi football-data.org, có nội dung hiện được cho người dùng
enum FootballAPIError: LocalizedError {
    /// Server trả lời bằng một thông báo lỗi, ví dụ 403 hoặc 429
    case server(code: Int?, message: String?)
    case network(String)
    case invalidData
    
    var errorDescription: String? {
        switch self {
        case .server(let code, let message):
            if let message, !message.isEmpty { return message }
            guard let code else { return "The server could not process this request." }
            return "The server could not process this request (error \(code))."
        case .network(let reason):
            return reason
        case .invalidData:
            return "The server returned data the app could not read."
        }
    }
}

// MARK: - Response

/// Bọc response để nhận ra body báo lỗi.
///
/// DTO có toàn trường optional nên body `{"message": ..., "errorCode": 429}` vẫn decode được thành dữ liệu rỗng.
/// `Networking` không kiểm tra mã HTTP, vì vậy phải kiểm tra body trước khi decode dữ liệu.
struct FootballAPIResponse<Value: Decodable>: Decodable {
    let value: Value
    
    init(from decoder: Decoder) throws {
        if let body = try? ErrorBody(from: decoder), body.isError {
            throw FootballAPIError.server(code: body.code, message: body.message)
        }
        value = try Value(from: decoder)
    }
    
    /// Server dùng `errorCode` cho phần lớn lỗi và `error` cho 404
    private struct ErrorBody: Decodable {
        var message: String?
        var errorCode: Int?
        var error: Int?
        
        var code: Int? { errorCode ?? error }
        var isError: Bool { code != nil || message != nil }
    }
}

// MARK: - Client

protocol FootballAPIClient: APIExecution {}

extension FootballAPIClient {
    func fetch<Value: Decodable, Router: HttpRouter>(
        _ endpoint: Router
    ) async throws -> Value where Router.ResponseType == FootballAPIResponse<Value> {
        do {
            return try await sendRequest(for: endpoint).value
        } catch APIError.decodingError(let error) {
            throw error as? FootballAPIError ?? .invalidData
        } catch APIError.requestError(let error) {
            let reason = error.underlyingError?.localizedDescription ?? error.localizedDescription
            throw FootballAPIError.network(reason)
        }
    }
}
