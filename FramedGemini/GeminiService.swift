import Foundation

struct GeminiResult {
    let arrow: String
    let tip: String
    let score: Double
}

enum GeminiService {
    static func analyze(imageData: Data, apiKey: String) async throws -> GeminiResult {
        var components = URLComponents(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent")!
        components.queryItems = [URLQueryItem(name: "key", value: apiKey)]
        let url = components.url!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let base64 = imageData.base64EncodedString()
        let prompt = "You are a photo composition coach. Analyze this image and reply with strict JSON only: {\"arrow\":\"LEFT|RIGHT|UP|DOWN|ZOOM_IN|ZOOM_OUT|PERFECT\",\"tip\":\"short Hebrew instruction max 5 words\",\"score\":1-10}. No extra text."

        let body: [String: Any] = [
            "contents": [
                [
                    "parts": [
                        ["text": prompt],
                        ["inline_data": [
                            "mime_type": "image/jpeg",
                            "data": base64
                        ]]
                    ]
                ]
            ],
            "generationConfig": [
                "responseMimeType": "application/json"
            ]
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let textPart = parts.first?["text"] as? String else {
            throw URLError(.cannotParseResponse)
        }

        var cleaned = textPart.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            cleaned = cleaned.replacingOccurrences(of: "```json", with: "")
            cleaned = cleaned.replacingOccurrences(of: "```", with: "")
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let textData = cleaned.data(using: .utf8),
              let resultJson = try JSONSerialization.jsonObject(with: textData) as? [String: Any] else {
            throw URLError(.cannotParseResponse)
        }

        let arrow = resultJson["arrow"] as? String ?? "PERFECT"
        let tip = resultJson["tip"] as? String ?? ""
        let score = (resultJson["score"] as? NSNumber)?.doubleValue ?? 0
        return GeminiResult(arrow: arrow, tip: tip, score: score)
    }
}