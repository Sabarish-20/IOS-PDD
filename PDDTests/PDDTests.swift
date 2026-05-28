import Foundation
import Testing
@testable import PDD

struct PDDTests {

    @Test func memoryProfile_roundTripsRelationship() {
        let profile = GBMemoryProfile(fullName: "Alex", relationship: .spouse)
        #expect(profile.relationship == .spouse)
        profile.relationship = .friend
        #expect(profile.relationshipRaw == GBRelationship.friend.rawValue)
        #expect(profile.relationship == .friend)
    }

    @Test func memoryItem_roundTripsTypeAndEmotion() {
        let item = GBMemoryItem(
            type: .story,
            caption: "Sunday dinner",
            sharedBy: "Jamie",
            memoryDate: Date(timeIntervalSince1970: 0),
            emotion: .bittersweet
        )
        #expect(item.type == .story)
        #expect(item.emotion == .bittersweet)
        item.type = .photo
        item.emotion = .peaceful
        #expect(item.typeRaw == GBMemoryType.photo.rawValue)
        #expect(item.emotionRaw == GBEmotionTag.peaceful.rawValue)
    }

    @Test func appState_appearancePersistsKey() {
        let key = "gb.appearance"
        UserDefaults.standard.removeObject(forKey: key)
        let state = AppState()
        state.setAppearance(.dark)
        #expect(UserDefaults.standard.string(forKey: key) == AppState.Appearance.dark.rawValue)
        UserDefaults.standard.removeObject(forKey: key)
    }
}
