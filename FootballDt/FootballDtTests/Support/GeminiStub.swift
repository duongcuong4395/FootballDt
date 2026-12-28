//
//  GeminiStub.swift
//  FootballDtTests
//

import Foundation

/// Trả lời thay máy chủ Gemini, để test chạy qua `GeminiAIService` thật mà không cần mạng hay key.
/// Chỉ chặn request tới host của Gemini.
final class GeminiStub: URLProtocol, @unchecked Sendable {
    struct Reply: Sendable {
        var status = 200
        var body = ""
        /// `false`: gửi `body` rồi giữ kết nối mở, như khi Gemini đang viết dở
        var finishes = true
    }
    
    private struct Log {
        var reply = Reply()
        var requests: [URLRequest] = []
        var stopped = 0
    }
    
    private static let lock = NSLock()
    nonisolated(unsafe) private static var log = Log()
    
    static var requests: [URLRequest] { lock.withLock { log.requests } }
    /// Số request đã đóng, vì xong hoặc vì bị hủy
    static var stopped: Int { lock.withLock { log.stopped } }
    
    static func start(_ reply: Reply) {
        lock.withLock { log = Log(reply: reply) }
        URLProtocol.registerClass(GeminiStub.self)
    }
    
    static func stop() {
        URLProtocol.unregisterClass(GeminiStub.self)
    }
    
    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host() == "generativelanguage.googleapis.com"
    }
    
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    
    override func startLoading() {
        let reply = Self.lock.withLock {
            Self.log.requests.append(request)
            return Self.log.reply
        }
        let response = HTTPURLResponse(
            url: request.url!
            , statusCode: reply.status
            , httpVersion: "HTTP/1.1"
            , headerFields: ["Content-Type": "text/event-stream"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.body.utf8))
        if reply.finishes {
            client?.urlProtocolDidFinishLoading(self)
        }
    }
    
    override func stopLoading() {
        Self.lock.withLock { Self.log.stopped += 1 }
    }
}

extension GeminiStub {
    static func chunk(_ text: String, finishReason: String? = nil) -> String {
        let reason = finishReason.map { #","finishReason":"\#($0)""# } ?? ""
        return #"{"candidates":[{"content":{"role":"model","parts":[{"text":"\#(text)"}]}\#(reason),"index":0}]}"#
    }
    
    static func events(_ chunks: String...) -> String {
        chunks.map { "data: \($0)\r\n\r\n" }.joined()
    }
    
    static func error(_ code: Int, _ status: String, _ message: String, reason: String? = nil) -> Reply {
        let details = reason.map {
            #","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"\#($0)","domain":"googleapis.com"}]"#
        } ?? ""
        return Reply(
            status: code
            , body: #"{"error":{"code":\#(code),"message":"\#(message)","status":"\#(status)"\#(details)}}"#
        )
    }
}
