import Foundation
import SwiftData

@Model
final class GBUser {
    var id: UUID
    var displayName: String
    var createdAt: Date

    init(id: UUID = UUID(), displayName: String, createdAt: Date = Date()) {
        self.id = id
        self.displayName = displayName
        self.createdAt = createdAt
    }
}

enum GBRelationship: String, CaseIterable, Codable {
    case parent = "Parent"
    case spouse = "Spouse"
    case child = "Child"
    case friend = "Friend"
    case other = "Other"
}

enum GBPersonalityTrait: String, CaseIterable, Codable, Hashable {
    case funny = "Funny"
    case serious = "Serious"
    case warm = "Warm"
    case wise = "Wise"
    case energetic = "Energetic"
    case calm = "Calm"
}

enum GBLoveLanguage: String, CaseIterable, Codable {
    case words = "Words"
    case hugs = "Hugs"
    case acts = "Acts"
    case gifts = "Gifts"
}

@Model
final class GBMemoryProfile {
    var id: UUID
    var fullName: String
    var dateOfBirth: Date?
    var dateOfPassing: Date?
    var relationshipRaw: String
    var gender: String?
    var profilePhotoData: Data?

    var personalityTraitsRaw: [String]
    var alwaysSaid: String
    var loveLanguageRaw: String
    var topicsLoved: [String]

    var voiceAssetNote: String?

    init(
        id: UUID = UUID(),
        fullName: String,
        dateOfBirth: Date? = nil,
        dateOfPassing: Date? = nil,
        relationship: GBRelationship = .other,
        gender: String? = nil,
        profilePhotoData: Data? = nil,
        personalityTraits: [GBPersonalityTrait] = [],
        alwaysSaid: String = "",
        loveLanguage: GBLoveLanguage = .words,
        topicsLoved: [String] = [],
        voiceAssetNote: String? = nil
    ) {
        self.id = id
        self.fullName = fullName
        self.dateOfBirth = dateOfBirth
        self.dateOfPassing = dateOfPassing
        self.relationshipRaw = relationship.rawValue
        self.gender = gender
        self.profilePhotoData = profilePhotoData
        self.personalityTraitsRaw = personalityTraits.map(\.rawValue)
        self.alwaysSaid = alwaysSaid
        self.loveLanguageRaw = loveLanguage.rawValue
        self.topicsLoved = topicsLoved
        self.voiceAssetNote = voiceAssetNote
    }

    var relationship: GBRelationship {
        get { GBRelationship(rawValue: relationshipRaw) ?? .other }
        set { relationshipRaw = newValue.rawValue }
    }

    var personalityTraits: [GBPersonalityTrait] {
        get { personalityTraitsRaw.compactMap(GBPersonalityTrait.init(rawValue:)) }
        set { personalityTraitsRaw = newValue.map(\.rawValue) }
    }

    var loveLanguage: GBLoveLanguage {
        get { GBLoveLanguage(rawValue: loveLanguageRaw) ?? .words }
        set { loveLanguageRaw = newValue.rawValue }
    }
}

enum GBMemoryType: String, CaseIterable, Codable {
    case photo = "Photo"
    case voice = "Voice Note"
    case video = "Video"
    case story = "Written Story"
}

enum GBEmotionTag: String, CaseIterable, Codable {
    case happy = "Happy"
    case funny = "Funny"
    case proud = "Proud"
    case bittersweet = "Bittersweet"
    case peaceful = "Peaceful"
}

@Model
final class GBMemoryItem {
    var id: UUID
    var createdAt: Date
    var typeRaw: String
    var caption: String
    var sharedBy: String
    var memoryDate: Date
    var emotionRaw: String

    var thumbnailData: Data?
    var contentNote: String?

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        type: GBMemoryType,
        caption: String,
        sharedBy: String,
        memoryDate: Date,
        emotion: GBEmotionTag,
        thumbnailData: Data? = nil,
        contentNote: String? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.typeRaw = type.rawValue
        self.caption = caption
        self.sharedBy = sharedBy
        self.memoryDate = memoryDate
        self.emotionRaw = emotion.rawValue
        self.thumbnailData = thumbnailData
        self.contentNote = contentNote
    }

    var type: GBMemoryType {
        get { GBMemoryType(rawValue: typeRaw) ?? .photo }
        set { typeRaw = newValue.rawValue }
    }

    var emotion: GBEmotionTag {
        get { GBEmotionTag(rawValue: emotionRaw) ?? .peaceful }
        set { emotionRaw = newValue.rawValue }
    }
}

@Model
final class GBJournalEntry {
    var id: UUID
    var date: Date
    var prompt: String
    var body: String
    var mood: Int // 0...4

    init(id: UUID = UUID(), date: Date, prompt: String, body: String, mood: Int) {
        self.id = id
        self.date = date
        self.prompt = prompt
        self.body = body
        self.mood = mood
    }
}

@Model
final class GBCollaborator {
    var id: UUID
    var name: String
    var memoriesAdded: Int

    init(id: UUID = UUID(), name: String, memoriesAdded: Int = 0) {
        self.id = id
        self.name = name
        self.memoriesAdded = memoriesAdded
    }
}

