// ─────────────────────────────────────────
// FILE: BMO Vault/ShareExtension/ShareView.swift
// TARGET: Share Extension
// ─────────────────────────────────────────

import SwiftUI

struct ShareView: View {
    @StateObject private var viewModel: ShareExtensionViewModel

    var onCancel: () -> Void
    var onDone: () -> Void

    init(
        viewModel: ShareExtensionViewModel = ShareExtensionViewModel(),
        onCancel: @escaping () -> Void,
        onDone: @escaping () -> Void
    ) {
        _viewModel = StateObject(wrappedValue: viewModel)
        self.onCancel = onCancel
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    BMOBezelView {
                        VStack(spacing: 12) {
                            Image(systemName: headerIcon)
                                .font(.system(size: 42, weight: .black))
                                .foregroundStyle(Color.bmoActionBlue)

                            Text("Save to Vault")
                                .font(.system(.title2, design: .rounded, weight: .black))

                            Text(viewModel.state.title)
                                .font(.headline.weight(.black))

                            Text(viewModel.state.detail)
                                .font(.subheadline.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .foregroundStyle(Color.bmoScreenInk.opacity(0.7))
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label(
                            "BMO Vault imports local files and saves web links as bookmarks only.",
                            systemImage: "checkmark.shield.fill"
                        )
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.bmoCream.opacity(0.82))

                        if viewModel.previewItems.isEmpty {
                            ProgressView()
                                .tint(Color.bmoYellow)
                                .frame(maxWidth: .infinity, alignment: .center)
                        } else {
                            ForEach(viewModel.previewItems) { item in
                                SharePreviewRow(item: item)
                            }
                        }
                    }
                    .roundedHUD()

                    if viewModel.containsWebBookmark, viewModel.canSave {
                        Text("Open Online only - saved as a link bookmark")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(Color.bmoYellow)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .roundedHUD()

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Bookmark Notes")
                                .font(.headline.weight(.black))

                            TextField("Optional notes", text: $viewModel.notes, axis: .vertical)
                                .lineLimit(2...4)
                                .textFieldStyle(.roundedBorder)
                        }
                        .roundedHUD()
                    }

                    actionArea
                }
                .padding(18)
            }
            .background(Color.bmoDeepBackground.ignoresSafeArea())
            .navigationTitle("BMO Vault")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
            }
            .task {
                await viewModel.loadSharedItemsIfNeeded()
            }
        }
    }

    private var headerIcon: String {
        switch viewModel.state {
        case .saved:
            return "checkmark.circle.fill"
        case .unsupported, .failed:
            return "exclamationmark.triangle.fill"
        case .importing, .validating:
            return "arrow.triangle.2.circlepath"
        case .idle, .ready:
            return "square.and.arrow.down.fill"
        }
    }

    private var readyButtonTitle: String {
        if viewModel.containsWebBookmark && !viewModel.containsLocalMedia {
            return "Save Bookmark"
        }

        if viewModel.containsLocalMedia && !viewModel.containsWebBookmark {
            return "Import to BMO Vault"
        }

        return "Save to BMO Vault"
    }

    private var readyButtonIcon: String {
        viewModel.containsWebBookmark && !viewModel.containsLocalMedia ? "bookmark.fill" : "tray.and.arrow.down.fill"
    }

    private var readyButtonTint: Color {
        viewModel.containsWebBookmark && !viewModel.containsLocalMedia ? Color.bmoMutedTeal : Color.bmoGreenButton
    }

    @ViewBuilder
    private var actionArea: some View {
        switch viewModel.state {
        case .validating, .importing:
            ProgressView()
                .tint(Color.bmoYellow)
                .frame(maxWidth: .infinity)
                .roundedHUD()
        case .ready:
            ShareActionButton(
                title: readyButtonTitle,
                systemImage: readyButtonIcon,
                tint: readyButtonTint
            ) {
                Task {
                    await viewModel.save()
                }
            }
            .disabled(!viewModel.canSave)
        case .saved:
            VStack(spacing: 12) {
                ShareActionButton(
                    title: "Open BMO Vault",
                    systemImage: "arrow.up.forward.app.fill",
                    tint: Color.bmoActionBlue
                ) {
                    viewModel.openBMO()
                }

                Button("Done", action: onDone)
                    .font(.headline.weight(.bold))
            }
        case .unsupported, .failed:
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Accepted")
                        .font(.headline.weight(.black))
                    Text("MP3, M4A, AAC, WAV, MP4, MOV, Web Links")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.bmoCream.opacity(0.75))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .roundedHUD()

                Button("Done", action: onDone)
                    .font(.headline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .roundedHUD()
            }
        case .idle:
            EmptyView()
        }
    }
}

private struct ShareActionButton: View {
    let title: String
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.headline.weight(.black))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(tint, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.72), lineWidth: 3)
                )
                .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: 5)
                .foregroundStyle(.black)
        }
        .buttonStyle(.plain)
    }
}

private struct SharePreviewRow: View {
    let item: ShareExtensionViewModel.PreviewItem

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.kind.systemImage)
                .font(.system(size: 22, weight: .black))
                .frame(width: 42, height: 42)
                .background(Color.bmoYellow, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .foregroundStyle(.black)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.subheadline.weight(.black))
                    .lineLimit(1)

                Text("\(item.kind.title) - \(item.subtitle)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.bmoCream.opacity(0.7))
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
    }
}

#if DEBUG_PREVIEWS
#Preview {
    ShareView(onCancel: {}, onDone: {})
}

#endif
