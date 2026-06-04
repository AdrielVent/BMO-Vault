import UniformTypeIdentifiers

extension UTType {
    static var bmoSupportedMediaTypes: [UTType] {
        ["mp3", "m4a", "aac", "wav", "mp4", "mov"].compactMap {
            UTType(filenameExtension: $0)
        }
    }
}
