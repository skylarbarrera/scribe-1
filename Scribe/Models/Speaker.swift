import Foundation

struct Speaker: Identifiable, Codable, Hashable {
    var id: String { name }
    let name: String
    var email: String?

    init(name: String, email: String? = nil) {
        self.name = name
        self.email = email
    }
}

// MARK: - API Response Shapes

struct SpeakersResponse: Codable {
    let speakers: [Speaker]
}
