import Foundation
import Observation

@Observable
@MainActor
final class TagsViewModel {
    var tags: [Tag] = []
}
