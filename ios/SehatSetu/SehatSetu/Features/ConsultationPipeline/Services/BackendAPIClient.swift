import Foundation

enum BackendAPIError: LocalizedError {
    case invalidBaseURL
    case invalidResponse
    case missingAuthToken
    case invalidFile
    case unauthorized
    case localServerOnDevice(host: String)
    case connectionFailed(baseURL: String)
    case server(message: String)

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "The backend API base URL is invalid."
        case .invalidResponse:
            return "The backend returned an invalid response."
        case .missingAuthToken:
            return "Your session expired. Please sign in again."
        case .invalidFile:
            return "The recorded audio file could not be read."
        case .unauthorized:
            return "The backend request was not authorized."
        case .localServerOnDevice(let host):
            return "The app is pointing at \(host), which only works in the Simulator. On a physical iPhone, set SehatSetuBackendBaseURL to your Mac's LAN IP or deployed backend URL."
        case .connectionFailed(let baseURL):
            return "Could not connect to the consultation backend at \(baseURL). Make sure the backend server is running and the iPhone can reach it on the same network."
        case .server(let message):
            return message
        }
    }
}

struct MultipartPart {
    let name: String
    let filename: String?
    let mimeType: String?
    let data: Data

    init(name: String, text: String) {
        self.name = name
        self.filename = nil
        self.mimeType = nil
        self.data = Data(text.utf8)
    }

    init(name: String, filename: String, mimeType: String, data: Data) {
        self.name = name
        self.filename = filename
        self.mimeType = mimeType
        self.data = data
    }
}

@MainActor
final class BackendAPIClient {
    static let shared = BackendAPIClient()
    private let demoModeDefaultsKey = "sehatsetu.demoMode"

    private let session: URLSession
    private let supabase = SupabaseManager.shared

    private init(session: URLSession = .shared) {
        self.session = session
    }

    var baseURL: URL? {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "SehatSetuBackendBaseURL") as? String,
           let url = URL(string: configured),
           !configured.isEmpty {
            return url
        }
        return URL(string: "http://127.0.0.1:3000")
    }

    func getJSON<T: Decodable>(path: String) async throws -> T {
        var request = try await makeRequest(path: path, method: "GET")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return try await perform(request)
    }

    func postJSON<Body: Encodable, T: Decodable>(path: String, body: Body) async throws -> T {
        var request = try await makeRequest(path: path, method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(body)
        return try await perform(request)
    }

    func postEmpty<T: Decodable>(path: String) async throws -> T {
        var request = try await makeRequest(path: path, method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return try await perform(request)
    }

    func patchJSON<Body: Encodable, T: Decodable>(path: String, body: Body) async throws -> T {
        var request = try await makeRequest(path: path, method: "PATCH")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(body)
        return try await perform(request)
    }

    func postMultipart<T: Decodable>(path: String, parts: [MultipartPart]) async throws -> T {
        let boundary = "Boundary-\(UUID().uuidString)"
        var request = try await makeRequest(path: path, method: "POST")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = buildMultipartBody(boundary: boundary, parts: parts)
        return try await perform(request)
    }

    private func makeRequest(path: String, method: String) async throws -> URLRequest {
        guard let baseURL else {
            throw BackendAPIError.invalidBaseURL
        }
        #if !targetEnvironment(simulator)
        if let host = baseURL.host,
           host == "127.0.0.1" || host == "localhost" {
            throw BackendAPIError.localServerOnDevice(host: host)
        }
        #endif
        let cleanedPath = path.hasPrefix("/") ? String(path.dropFirst()) : path
        let url = baseURL.appending(path: cleanedPath)

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 120
        
        // Force fresh connection to avoid stale socket resets on hotspots
        request.setValue("close", forHTTPHeaderField: "Connection")
        
        let isDemoMode = UserDefaults.standard.bool(forKey: demoModeDefaultsKey)
        if isDemoMode {
            request.setValue("true", forHTTPHeaderField: "X-SehatSetu-Demo-Mode")
        }

        if let token = await supabase.currentAccessToken, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        } else if isDemoMode {
            // Demo mode handles auth server-side with the header above
        } else {
            throw BackendAPIError.missingAuthToken
        }
        return request
    }

    private func perform<T: Decodable>(_ request: URLRequest) async throws -> T {
        let maxAttempts = 3
        var lastError: Error?

        for attempt in 0..<maxAttempts {
            print("[BackendAPIClient] \(request.httpMethod ?? "POST") attempt \(attempt + 1) -> \(request.url?.absoluteString ?? "")")
            
            do {
                let (data, response) = try await session.data(for: request)
                
                guard let http = response as? HTTPURLResponse else {
                    throw BackendAPIError.invalidResponse
                }

                guard (200..<300).contains(http.statusCode) else {
                    if http.statusCode == 401 || http.statusCode == 403 {
                        throw BackendAPIError.unauthorized
                    }
                    let message = decodeServerError(from: data)
                    throw BackendAPIError.server(message: message)
                }

                return try JSONDecoder().decode(T.self, from: data)
            } catch {
                lastError = error
                let nsError = error as NSError
                let domain = nsError.domain
                let code = nsError.code
                let desc = nsError.localizedDescription
                
                print("[BackendAPIClient] ⚠️ Attempt \(attempt + 1) FAILED: [\(domain):\(code)] \(desc)")
                
                let isRetryable = domain == NSURLErrorDomain && (
                    code == URLError.timedOut.rawValue ||
                    code == URLError.cannotConnectToHost.rawValue ||
                    code == URLError.networkConnectionLost.rawValue ||
                    code == URLError.notConnectedToInternet.rawValue ||
                    code == URLError.cannotFindHost.rawValue ||
                    code == URLError.dnsLookupFailed.rawValue
                )
                
                if isRetryable && attempt < maxAttempts - 1 {
                    let delay = UInt64(pow(2.0, Double(attempt)) * 1_500_000_000)
                    print("[BackendAPIClient] 🔄 Retrying in \(Double(delay)/1_000_000_000)s after network flap...")
                    try? await Task.sleep(nanoseconds: delay)
                    continue
                }
                throw error
            }
        }
        
        throw lastError ?? BackendAPIError.invalidResponse
    }

    private func decodeServerError(from data: Data) -> String {
        struct ErrorPayload: Decodable {
            let error: String?
            let message: String?
        }

        if let payload = try? JSONDecoder().decode(ErrorPayload.self, from: data) {
            return payload.error ?? payload.message ?? "The backend request failed."
        }

        return String(data: data, encoding: .utf8) ?? "The backend request failed."
    }

    private func buildMultipartBody(boundary: String, parts: [MultipartPart]) -> Data {
        var body = Data()

        for part in parts {
            body.append(Data("--\(boundary)\r\n".utf8))
            if let filename = part.filename, let mimeType = part.mimeType {
                body.append(
                    Data(
                        "Content-Disposition: form-data; name=\"\(part.name)\"; filename=\"\(filename)\"\r\n".utf8
                    )
                )
                body.append(Data("Content-Type: \(mimeType)\r\n\r\n".utf8))
                body.append(part.data)
                body.append(Data("\r\n".utf8))
            } else {
                body.append(Data("Content-Disposition: form-data; name=\"\(part.name)\"\r\n\r\n".utf8))
                body.append(part.data)
                body.append(Data("\r\n".utf8))
            }
        }

        body.append(Data("--\(boundary)--\r\n".utf8))
        return body
    }
}
