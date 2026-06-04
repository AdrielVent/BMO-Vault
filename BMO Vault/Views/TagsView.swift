import SwiftUI

struct TagsView: View {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @EnvironmentObject private var playerViewModel: PlayerViewModel
    @State private var isShowingCreateTag = false
    @State private var newTagName = ""
    @State private var selectedColorHex = TagPalette.defaultColor

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let errorMessage = libraryViewModel.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline.weight(.semibold))
                        .roundedHUD()
                }

                if libraryViewModel.tags.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(libraryViewModel.tags) { tag in
                            NavigationLink {
                                TagDetailView(tagID: tag.id)
                                    .environmentObject(libraryViewModel)
                                    .environmentObject(playerViewModel)
                            } label: {
                                TagCardView(
                                    tag: tag,
                                    countText: libraryViewModel.tagCountText(for: tag)
                                )
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) {
                                    Task {
                                        await libraryViewModel.deleteTag(tag)
                                    }
                                } label: {
                                    Label("Delete Tag", systemImage: "trash.fill")
                                }
                            }
                        }
                    }
                }
            }
            .padding(18)
            .padding(.bottom, 96)
        }
        .background(Color.bmoDeepBackground.ignoresSafeArea())
        .navigationTitle("Tags")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.bmoDeepBackground, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    newTagName = ""
                    selectedColorHex = TagPalette.defaultColor
                    isShowingCreateTag = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Create Tag")
            }
        }
        .sheet(isPresented: $isShowingCreateTag) {
            CreateTagSheet(
                tagName: $newTagName,
                colorHex: $selectedColorHex
            ) {
                Task {
                    await libraryViewModel.createTag(named: newTagName, colorHex: selectedColorHex)
                    isShowingCreateTag = false
                }
            }
            .presentationDetents([.medium])
        }
        .task {
            await libraryViewModel.loadLibrary()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "tag.fill")
                .font(.system(size: 42, weight: .bold))
                .foregroundStyle(Color.bmoYellow)

            Text("No tags")
                .font(.headline)

            Text("Create custom labels for moods, projects, trips, or formats.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.bmoCream.opacity(0.72))
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .roundedHUD()
    }
}

private struct TagCardView: View {
    let tag: Tag
    let countText: String

    var body: some View {
        HStack(spacing: 14) {
            Circle()
                .fill(Color(bmoHex: tag.colorHex))
                .frame(width: 46, height: 46)
                .overlay(Circle().strokeBorder(Color.black.opacity(0.65), lineWidth: 3))

            VStack(alignment: .leading, spacing: 5) {
                Text(tag.name)
                    .font(.headline)
                    .lineLimit(1)

                Text(countText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.bmoCream.opacity(0.68))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.headline.weight(.black))
                .foregroundStyle(Color.bmoCream.opacity(0.7))
        }
        .roundedHUD()
    }
}

private struct TagDetailView: View {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @EnvironmentObject private var playerViewModel: PlayerViewModel
    let tagID: Tag.ID

    @State private var isShowingAddMedia = false

    private var tag: Tag? {
        libraryViewModel.tags.first { $0.id == tagID }
    }

    private var taggedMedia: [MediaFile] {
        guard let tag else { return [] }
        return libraryViewModel.mediaFiles(for: tag)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let tag {
                    BMOBezelView {
                        HStack(spacing: 14) {
                            Circle()
                                .fill(Color(bmoHex: tag.colorHex))
                                .frame(width: 54, height: 54)
                                .overlay(Circle().strokeBorder(Color.black.opacity(0.65), lineWidth: 3))

                            VStack(alignment: .leading, spacing: 6) {
                                Text(tag.name)
                                    .font(.system(.title2, design: .rounded, weight: .black))
                                Text(libraryViewModel.tagCountText(for: tag))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.bmoScreenInk.opacity(0.68))
                            }

                            Spacer()
                        }
                    }

                    if taggedMedia.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "tag.slash.fill")
                                .font(.system(size: 40, weight: .bold))
                                .foregroundStyle(Color.bmoYellow)
                            Text("No files with this tag")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(24)
                        .roundedHUD()
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(taggedMedia) { media in
                                Button {
                                    playerViewModel.play(media: media, in: taggedMedia)
                                } label: {
                                    MediaCardView(
                                        media: media,
                                        isCurrent: playerViewModel.currentMedia?.id == media.id,
                                        isPlaying: playerViewModel.currentMedia?.id == media.id && playerViewModel.isPlaying
                                    )
                                }
                                .buttonStyle(.plain)
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            Task {
                                                await libraryViewModel.setTag(tag, isAssigned: false, for: media)
                                            }
                                        } label: {
                                            Label("Remove Tag", systemImage: "tag.slash.fill")
                                        }
                                    }
                            }
                        }
                    }
                }
            }
            .padding(18)
            .padding(.bottom, 96)
        }
        .background(Color.bmoDeepBackground.ignoresSafeArea())
        .navigationTitle("Tag")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.bmoDeepBackground, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingAddMedia = true
                } label: {
                    Image(systemName: "plus")
                }
                .disabled(tag == nil)
                .accessibilityLabel("Assign Tag")
            }
        }
        .confirmationDialog("Assign Tag", isPresented: $isShowingAddMedia, titleVisibility: .visible) {
            if let tag {
                ForEach(libraryViewModel.mediaFiles) { media in
                    let isAssigned = libraryViewModel.isTag(tag, assignedTo: media)

                    Button(isAssigned ? "Remove \(media.displayTitle)" : media.displayTitle) {
                        Task {
                            await libraryViewModel.setTag(tag, isAssigned: !isAssigned, for: media)
                        }
                    }
                }
            }
        }
    }
}

private struct CreateTagSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var tagName: String
    @Binding var colorHex: String
    let onCreate: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                TextField("Tag name", text: $tagName)
                    .textFieldStyle(.roundedBorder)

                Text("Color")
                    .font(.headline)
                    .foregroundStyle(Color.bmoCream)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 14) {
                    ForEach(TagPalette.colors, id: \.self) { hex in
                        Button {
                            colorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(bmoHex: hex))
                                .frame(width: 44, height: 44)
                                .overlay(
                                    Circle()
                                        .strokeBorder(colorHex == hex ? Color.bmoCream : Color.black.opacity(0.5), lineWidth: 3)
                                )
                        }
                        .accessibilityLabel(hex)
                    }
                }

                Spacer()
            }
            .padding(22)
            .background(Color.bmoDeepBackground.ignoresSafeArea())
            .navigationTitle("New Tag")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        onCreate()
                    }
                    .disabled(tagName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

private enum TagPalette {
    static let defaultColor = "#22B8A7"
    static let colors = [
        "#22B8A7",
        "#45EA6A",
        "#F5D23D",
        "#1F7BDB",
        "#F03B47",
        "#F68B3D",
        "#B56BFF",
        "#78E6FF",
        "#F7A8D8",
        "#EAF5E4"
    ]
}

#if DEBUG_PREVIEWS
#Preview {
    NavigationStack {
        TagsView()
            .environmentObject(LibraryViewModel())
            .environmentObject(PlayerViewModel())
    }
}

#endif
