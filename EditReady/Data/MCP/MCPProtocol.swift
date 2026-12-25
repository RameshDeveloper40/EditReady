import Foundation

nonisolated enum JSONValue: Codable, Equatable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value.")
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value):
            try container.encode(value)
        case .number(let value):
            try container.encode(value)
        case .bool(let value):
            try container.encode(value)
        case .object(let value):
            try container.encode(value)
        case .array(let value):
            try container.encode(value)
        case .null:
            try container.encodeNil()
        }
    }

    var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    var doubleValue: Double? {
        if case .number(let value) = self { return value }
        return nil
    }

    var boolValue: Bool? {
        if case .bool(let value) = self { return value }
        return nil
    }

    var intValue: Int? {
        guard case .number(let value) = self, value.rounded() == value else { return nil }
        return Int(value)
    }

    var objectValue: [String: JSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }
}

nonisolated struct JSONRPCRequest: Decodable, Equatable, Sendable {
    let jsonrpc: String?
    let id: JSONValue?
    let method: String
    let params: JSONValue?

    var isNotification: Bool { id == nil }
}

nonisolated struct JSONRPCError: Codable, Equatable, Sendable {
    let code: Int
    let message: String

    static let parseError = JSONRPCError(code: -32700, message: "Parse error")
    static let methodNotFound = JSONRPCError(code: -32601, message: "Method not found")
    static let invalidParams = JSONRPCError(code: -32602, message: "Invalid params")
}

nonisolated struct JSONRPCResponse: Codable, Equatable, Sendable {
    let jsonrpc = "2.0"
    let id: JSONValue?
    let result: JSONValue?
    let error: JSONRPCError?

    static func success(id: JSONValue?, result: JSONValue) -> JSONRPCResponse {
        JSONRPCResponse(id: id, result: result, error: nil)
    }

    static func failure(id: JSONValue?, error: JSONRPCError) -> JSONRPCResponse {
        JSONRPCResponse(id: id, result: nil, error: error)
    }
}

nonisolated struct MCPTool: Encodable, Equatable, Sendable {
    let name: String
    let description: String
    let inputSchema: JSONValue
}

nonisolated struct MCPToolResult: Codable, Equatable, Sendable {
    struct Content: Codable, Equatable, Sendable {
        let type: String
        let text: String
    }

    let content: [Content]
    let isError: Bool

    static func text(_ text: String, isError: Bool = false) -> MCPToolResult {
        MCPToolResult(content: [Content(type: "text", text: text)], isError: isError)
    }
}

nonisolated struct MCPHTTPRequest: Equatable, Sendable {
    let method: String
    let path: String
    let headers: [String: String]
    let body: Data

    var origin: String? { headers["origin"] }
    var authorization: String? { headers["authorization"] }
    var contentType: String? { headers["content-type"] }
}

nonisolated struct MCPHTTPReply: Equatable, Sendable {
    let status: Int
    let reason: String
    let headers: [String: String]
    let body: Data

    static func json(_ data: Data, status: Int = 200, headers: [String: String] = [:]) -> MCPHTTPReply {
        var allHeaders = headers
        allHeaders["Content-Type"] = "application/json"
        return MCPHTTPReply(status: status, reason: status == 200 ? "OK" : "Error", headers: allHeaders, body: data)
    }

    static func empty(status: Int, reason: String, headers: [String: String] = [:]) -> MCPHTTPReply {
        MCPHTTPReply(status: status, reason: reason, headers: headers, body: Data())
    }

    static func plainText(_ text: String, status: Int, reason: String) -> MCPHTTPReply {
        MCPHTTPReply(
            status: status,
            reason: reason,
            headers: ["Content-Type": "text/plain; charset=utf-8"],
            body: Data(text.utf8)
        )
    }
}

nonisolated func jsonValue<T: Encodable>(of value: T) throws -> JSONValue {
    let data = try JSONEncoder().encode(value)
    return try JSONDecoder().decode(JSONValue.self, from: data)
}
