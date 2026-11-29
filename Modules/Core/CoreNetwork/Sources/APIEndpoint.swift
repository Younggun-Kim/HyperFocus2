//
//  APIEndpoint.swift
//  CoreNetwork
//

import Foundation

/// 바깥(Data)에 공개하는 HTTP 메서드. Alamofire 타입을 드러내지 않으려고 따로 둔다.
public enum HTTPMethod: String, Sendable, Equatable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}

/// API 하나를 기술한다. Data의 `DataSource/Remote`가 API마다 타입 하나로 채택한다.
///
/// `Response`로 응답 타입을 함께 묶어, 잘못 연결하면 컴파일 에러가 나게 한다.
/// 본문을 쓰지 않는 API는 `EmptyResponse`로 둔다.
///
/// 주소의 앞부분(baseURL)은 `APIService`가 붙인다. 여기서는 경로만 적는다.
/// 실제 요청(`URLRequest`)으로 바꾸는 일은 `APIService`가 한다.
public protocol APIEndpoint<Response>: Sendable {
    /// 응답 봉투의 `data`에 들어 있는 타입
    associatedtype Response: Decodable & Sendable

    var path: String { get }
    var method: HTTPMethod { get }
    /// 주소 뒤에 `?이름=값`으로 붙인다. 비어 있으면 붙이지 않는다.
    var query: [String: String] { get }
    /// JSON으로 인코딩해 본문에 싣는다. `nil`이면 본문 없이 보낸다.
    var body: (any Encodable & Sendable)? { get }
    /// `true`면 `Authorization` 헤더를 붙여 보내고, 토큰이 없으면 요청을 보내지 않는다.
    var requiresAuth: Bool { get }
}

public extension APIEndpoint {
    var query: [String: String] { [:] }
    var body: (any Encodable & Sendable)? { nil }
    var requiresAuth: Bool { true }
}
