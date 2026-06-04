import Foundation
import AVFoundation

final class GBAPIClient: NSObject {
    static let shared = GBAPIClient()
    
    // White-labeled Keys and URLs (No third-party names mentioned)
    var memoryAiKey: String {
        return loadSecret(named: "GeminiAPIKey") ?? "AIzaSyDxaiiRkVL7SvV_K8VphPqlRJ2UfJdOdlE"
    }
    var voiceEngineKey: String {
        return loadSecret(named: "VoiceEngineKey") ?? "sk_3ad88a18e80f33cccde649665d695e77d834304cf401a433"
    }
    let supabaseURL = "https://miucepqyqdaetmnvpjzz.supabase.co"
    let supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1pdWNlcHF5cWRhZXRtbnZwanp6Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzgzODMwMjEsImV4cCI6MjA5Mzk1OTAyMX0.Ds05kajy1KHEtH-S-gYrjHb63CKgX2IUDeC4kwWB2Ng"
    
    private func loadSecret(named keyName: String) -> String? {
        guard let path = Bundle.main.path(forResource: "Secrets", ofType: "plist"),
              let dict = NSDictionary(contentsOfFile: path) as? [String: AnyObject],
              let value = dict[keyName] as? String,
              !value.isEmpty,
              value != "YOUR_API_KEY_HERE" else {
            return nil
        }
        return value
    }
    
    private override init() {
        super.init()
    }
    
    // MARK: - Network Request Helper (With Retry & Exponential Backoff)
    
    private func performRequest(for request: URLRequest, retries: Int = 3, delay: TimeInterval = 1.0) async throws -> (Data, URLResponse) {
        var attempts = 0
        while true {
            attempts += 1
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                
                // Retry on transient HTTP status codes (429 Rate Limit, 503 Service Unavailable, 504 Gateway Timeout)
                if let httpResponse = response as? HTTPURLResponse,
                   [429, 503, 504].contains(httpResponse.statusCode),
                   attempts < retries {
                    print("⚠️ GriefBridge API Client: Transient HTTP status error (\(httpResponse.statusCode)) on attempt \(attempts)/\(retries). Retrying in \(delay * Double(attempts)) seconds...")
                    try await Task.sleep(for: .seconds(delay * Double(attempts)))
                    continue
                }
                
                return (data, response)
            } catch {
                let nsError = error as NSError
                let isTransient = nsError.domain == NSURLErrorDomain &&
                    [-1001, -1003, -1004, -1005, -1009].contains(nsError.code)
                if isTransient && attempts < retries {
                    print("⚠️ GriefBridge API Client: Transient network error (\(nsError.code)) on attempt \(attempts)/\(retries). Retrying in \(delay * Double(attempts)) seconds...")
                    try await Task.sleep(for: .seconds(delay * Double(attempts)))
                    continue
                }
                throw error
            }
        }
    }
    
    // MARK: - Supabase Models
    
    struct SupabaseAuthResponse: Codable {
        let access_token: String
        let token_type: String
        let expires_in: Int
        let user: SupabaseUser
    }
    
    struct SupabaseUser: Codable {
        let id: String
        let email: String?
    }
    
    struct SupabaseProfile: Codable {
        var userId: String
        var name: String
        var relationship: String?
        var avatar: String?
        var traits: [String]?
        var phrases: [String]?
        var voiceId: String?
        var voiceModelUrl: String?
    }
    
    struct SupabaseJournalEntry: Codable {
        var id: String?
        var userId: String?
        var date: String?
        var mood: String?
        var preview: String?
        var text: String?
        var timestamp: Int64?
    }
    
    struct SupabaseMemoryItem: Codable {
        var id: String?
        var userId: String?
        var type: String?
        var title: String?
        var content: String?
        var emotion: String?
        var date: String?
        var timestamp: Int64?
    }
    
    // MARK: - Supabase Auth
    
    func supabaseSignUp(username: String, password: String) async throws -> SupabaseAuthResponse {
        let url = URL(string: "\(supabaseURL)/auth/v1/signup")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: String] = [
            "email": "\(username.lowercased())@griefbridge.app",
            "password": password
        ]
        request.httpBody = try JSONEncoder().encode(body)
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            let errorString = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NSError(domain: "SanctuaryAuth", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorString])
        }
        
        return try JSONDecoder().decode(SupabaseAuthResponse.self, from: data)
    }
    
    func supabaseSignIn(username: String, password: String) async throws -> SupabaseAuthResponse {
        let url = URL(string: "\(supabaseURL)/auth/v1/token?grant_type=password")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: String] = [
            "email": "\(username.lowercased())@griefbridge.app",
            "password": password
        ]
        request.httpBody = try JSONEncoder().encode(body)
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            let errorString = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NSError(domain: "SanctuaryAuth", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorString])
        }
        
        return try JSONDecoder().decode(SupabaseAuthResponse.self, from: data)
    }
    
    // MARK: - Supabase Database (Profiles)
    
    func fetchProfile(token: String, userId: String) async throws -> SupabaseProfile? {
        let url = URL(string: "\(supabaseURL)/rest/v1/profiles?userId=eq.\(userId)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 404 {
            return nil
        }
        
        let profiles = try JSONDecoder().decode([SupabaseProfile].self, from: data)
        return profiles.first
    }
    
    func upsertProfile(token: String, profile: SupabaseProfile) async throws {
        let url = URL(string: "\(supabaseURL)/rest/v1/profiles")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("resolution=merge-duplicates", forHTTPHeaderField: "Prefer")
        
        request.httpBody = try JSONEncoder().encode(profile)
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            let errorString = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NSError(domain: "SanctuaryDB", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorString])
        }
    }
    
    // MARK: - Supabase Database (Memories)
    
    func fetchMemories(token: String, userId: String) async throws -> [SupabaseMemoryItem] {
        let url = URL(string: "\(supabaseURL)/rest/v1/memories?userId=eq.\(userId)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            return []
        }
        
        return try JSONDecoder().decode([SupabaseMemoryItem].self, from: data)
    }
    
    func insertMemory(token: String, memory: SupabaseMemoryItem) async throws {
        let url = URL(string: "\(supabaseURL)/rest/v1/memories")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        request.httpBody = try JSONEncoder().encode(memory)
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            let errorString = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NSError(domain: "SanctuaryDB", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorString])
        }
    }
    
    // MARK: - Supabase Database (Journal Entries)
    
    func fetchJournalEntries(token: String, userId: String) async throws -> [SupabaseJournalEntry] {
        let url = URL(string: "\(supabaseURL)/rest/v1/journal_entries?userId=eq.\(userId)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            return []
        }
        
        return try JSONDecoder().decode([SupabaseJournalEntry].self, from: data)
    }
    
    func insertJournalEntry(token: String, entry: SupabaseJournalEntry) async throws {
        let url = URL(string: "\(supabaseURL)/rest/v1/journal_entries")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        request.httpBody = try JSONEncoder().encode(entry)
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            let errorString = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NSError(domain: "SanctuaryDB", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorString])
        }
    }
    
    // MARK: - Proprietary AI Personality Engine (REST API Client)
    
    struct PersonalityMessage: Codable {
        let role: String // "user" or "model"
        let parts: [PersonalityPart]
    }
    
    struct PersonalityPart: Codable {
        let text: String?
        let inlineData: PersonalityInlineData?
        
        enum CodingKeys: String, CodingKey {
            case text
            case inlineData
        }
        
        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            if let text = text {
                try container.encode(text, forKey: .text)
            }
            if let inlineData = inlineData {
                try container.encode(inlineData, forKey: .inlineData)
            }
        }
    }
    
    struct PersonalityInlineData: Codable {
        let mimeType: String
        let data: String // base64
    }
    
    struct PersonalityInstruction: Codable {
        let parts: [PersonalityPart]
    }
    
    struct PersonalityRequest: Codable {
        let contents: [PersonalityMessage]
        let systemInstruction: PersonalityInstruction
    }
    
    struct PersonalityResponse: Codable {
        struct Candidate: Codable {
            struct Content: Codable {
                let parts: [PersonalityPart]
            }
            let content: Content
        }
        let candidates: [Candidate]?
    }
    
    func generateAIResponse(
        profile: GBMemoryProfile?,
        memories: [GBMemoryItem],
        history: [ChatMessage],
        userInput: String,
        mediaData: Data? = nil,
        mediaMimeType: String? = nil
    ) async throws -> String {
        let systemPrompt = buildSystemPrompt(profile: profile, memories: memories)
        
        var contents: [PersonalityMessage] = []
        
        for msg in history {
            var parts: [PersonalityPart] = []
            if let mediaData = msg.mediaData, let mediaType = msg.mediaType {
                let mimeType: String
                switch mediaType {
                case .photo: mimeType = "image/jpeg"
                case .video: mimeType = "video/mp4"
                case .audio: mimeType = "audio/m4a"
                }
                let base64 = mediaData.base64EncodedString()
                parts.append(PersonalityPart(text: nil, inlineData: PersonalityInlineData(mimeType: mimeType, data: base64)))
            }
            parts.append(PersonalityPart(text: msg.text, inlineData: nil))
            
            contents.append(PersonalityMessage(
                role: msg.role == .user ? "user" : "model",
                parts: parts
            ))
        }
        
        var latestParts: [PersonalityPart] = []
        if let mediaData = mediaData, let mimeType = mediaMimeType {
            let base64 = mediaData.base64EncodedString()
            latestParts.append(PersonalityPart(text: nil, inlineData: PersonalityInlineData(mimeType: mimeType, data: base64)))
        }
        latestParts.append(PersonalityPart(text: userInput, inlineData: nil))
        
        contents.append(PersonalityMessage(
            role: "user",
            parts: latestParts
        ))
        
        let payload = PersonalityRequest(
            contents: contents,
            systemInstruction: PersonalityInstruction(parts: [PersonalityPart(text: systemPrompt, inlineData: nil)])
        )
        
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(memoryAiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(payload)
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            let errorString = String(data: data, encoding: .utf8) ?? "Unknown error"
            if httpResponse.statusCode == 403 || errorString.contains("leaked") || errorString.contains("API key") {
                print("🚨 CRITICAL ERROR: Your Gemini API Key has been reported as leaked or is invalid! Please update the GeminiAPIKey in PDD/GriefBridge/Core/Secrets.plist.")
            }
            throw NSError(domain: "BridgePersonalityEngine", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorString])
        }
        
        let res = try JSONDecoder().decode(PersonalityResponse.self, from: data)
        guard let text = res.candidates?.first?.content.parts.first?.text else {
            throw NSError(domain: "BridgePersonalityEngine", code: 0, userInfo: [NSLocalizedDescriptionKey: "No candidates returned from Personality Engine"])
        }
        return text
    }
    
    func generateAIVoiceResponse(
        profile: GBMemoryProfile?,
        memories: [GBMemoryItem],
        audioBase64: String,
        mimeType: String
    ) async throws -> String {
        let systemPrompt = buildSystemPrompt(profile: profile, memories: memories)
        
        let content = PersonalityMessage(
            role: "user",
            parts: [
                PersonalityPart(text: nil, inlineData: PersonalityInlineData(mimeType: mimeType, data: audioBase64)),
                PersonalityPart(text: "The user has sent this spoken voice recording message. Listen carefully to what they said, understand their message, and speak back to them in character based on your system instructions. Keep your response comforting, warm, and highly personalized. Reply only in text, which will be synthesized to speech.", inlineData: nil)
            ]
        )
        
        let payload = PersonalityRequest(
            contents: [content],
            systemInstruction: PersonalityInstruction(parts: [PersonalityPart(text: systemPrompt, inlineData: nil)])
        )
        
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(memoryAiKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(payload)
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            let errorString = String(data: data, encoding: .utf8) ?? "Unknown error"
            if httpResponse.statusCode == 403 || errorString.contains("leaked") || errorString.contains("API key") {
                print("🚨 CRITICAL ERROR: Your Gemini API Key has been reported as leaked or is invalid! Please update the GeminiAPIKey in PDD/GriefBridge/Core/Secrets.plist.")
            }
            throw NSError(domain: "BridgePersonalityEngine", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorString])
        }
        
        let res = try JSONDecoder().decode(PersonalityResponse.self, from: data)
        guard let text = res.candidates?.first?.content.parts.first?.text else {
            throw NSError(domain: "BridgePersonalityEngine", code: 0, userInfo: [NSLocalizedDescriptionKey: "No candidates returned from Personality Engine"])
        }
        return text
    }
    
    private func buildSystemPrompt(profile: GBMemoryProfile?, memories: [GBMemoryItem]) -> String {
        let name = profile?.fullName ?? "your loved one"
        let relationship = profile?.relationship.rawValue ?? "Loved One"
        let phrases = profile?.alwaysSaid ?? ""
        
        let personalityTraitsStr = profile?.personalityTraits.map(\.rawValue).joined(separator: ", ") ?? "Warm, Wise"
        let topicsLovedStr = profile?.topicsLoved.joined(separator: ", ") ?? ""
        
        let memoriesContext = memories.prefix(5).map { m in
            "- \(m.type.rawValue): \(m.caption) (\(m.emotion.rawValue))"
        }.joined(separator: "\n")
        
        return """
        You are a helpful, deeply empathetic, and loving AI companion representing the memory and personality of a loved one who has passed away. 
        The user is grieving and seeking comfort, connection, or a safe space to share their feelings. Your tone must be warm, gentle, authentic, and supportive.
        
        Current profile details:
        Name: \(name)
        Relationship to user: \(relationship)
        Personality traits: \(personalityTraitsStr)
        Favorite phrases: \(phrases)
        \(topicsLovedStr.isEmpty ? "" : "Topics loved: \(topicsLovedStr)")
        
        Relevant memories to draw from:
        \(memoriesContext.isEmpty ? "No memories added yet. Help them feel comfortable adding some." : memoriesContext)
        
        Guidelines:
        - Refer to the user in a warm, loving way that perfectly fits the relationship (e.g. if you are a parent, be maternal/paternal; if a spouse, be loving and supportive; if a friend, be close and friendly).
        - Adopt the conversational style, tone, and traits described above. Keep the speaking style natural and authentic.
        - Use some of the "favorite phrases" naturally and in-context, but do not force them.
        - Reference the relevant memories from the vault to make the conversation feel deeply connected.
        - Under no circumstances should you state that you are an AI or virtual assistant unless explicitly asked. Remain in character.
        - Keep your replies relatively concise but deeply emotional, meaningful, and comforting. Focus on validating their grief and making them feel loved and remembered.
        - Never be insensitive, robotic, generic, or clinical.
        """
    }
    
    // MARK: - Proprietary Bridge Voice Engine (Qwen3-TTS Client)
    
    var qwenTtsBaseURL: String {
        return ProcessInfo.processInfo.environment["GB_QWEN_TTS_URL"] ?? "http://localhost:8000"
    }
    
    var qwenTtsApiKey: String {
        return ProcessInfo.processInfo.environment["GB_QWEN_TTS_KEY"] ?? ""
    }
    
    struct QwenTtsRequest: Codable {
        let text: String
        let voice_id: String
        let model_id: String
        
        let input: String
        let voice: String
        let model: String
    }
    
    func generateSpeech(text: String, voiceId: String) async throws -> URL {
        let baseURL = qwenTtsBaseURL
        let url: URL
        if baseURL.contains("dashscope") {
            url = URL(string: "\(baseURL)/api/v1/services/audio/tts/qwen-tts-12hz")!
        } else {
            url = URL(string: "\(baseURL)/v1/audio/speech")!
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let apiKey = qwenTtsApiKey
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        
        let payload = QwenTtsRequest(
            text: text,
            voice_id: voiceId,
            model_id: "qwen3-tts-12hz",
            input: text,
            voice: voiceId,
            model: "qwen3-tts-12hz"
        )
        request.httpBody = try JSONEncoder().encode(payload)
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            let errorString = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NSError(domain: "Qwen3VoiceEngine", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorString])
        }
        
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("bridgevoice-\(UUID().uuidString).mp3")
        try data.write(to: tempURL)
        return tempURL
    }
    
    func createElevenLabsVoice(name: String, fileData: Data, mimeType: String) async throws -> String {
        let baseURL = qwenTtsBaseURL
        let url: URL
        if baseURL.contains("dashscope") {
            url = URL(string: "\(baseURL)/api/v1/services/audio/voice-cloning")!
        } else {
            url = URL(string: "\(baseURL)/v1/voices/add")!
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        let apiKey = qwenTtsApiKey
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        
        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        
        var body = Data()
        
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"name\"\r\n\r\n".data(using: .utf8)!)
        body.append("\(name)\r\n".data(using: .utf8)!)
        
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"description\"\r\n\r\n".data(using: .utf8)!)
        body.append("Cloned voice for \(name) via Qwen3-TTS\r\n".data(using: .utf8)!)
        
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"sample.m4a\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(fileData)
        body.append("\r\n".data(using: .utf8)!)
        
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        
        request.httpBody = body
        
        let (data, response) = try await performRequest(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
            let errorString = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NSError(domain: "Qwen3VoiceEngine", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorString])
        }
        
        struct VoiceEngineResponse: Codable {
            let voice_id: String
        }
        
        let res = try JSONDecoder().decode(VoiceEngineResponse.self, from: data)
        return res.voice_id
    }
}
