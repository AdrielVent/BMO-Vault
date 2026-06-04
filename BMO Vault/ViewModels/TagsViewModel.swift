import Combine
import Foundation

@MainActor
final class TagsViewModel: ObservableObject {
    @Published var tags: [Tag] = []
}
