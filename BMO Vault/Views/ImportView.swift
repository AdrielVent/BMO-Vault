import SwiftUI
import UniformTypeIdentifiers

struct ImportView: View {
    @EnvironmentObject private var viewModel: LibraryViewModel
    @State private var isFileImporterPresented = false

    private let supportedExtensions = ["MP3", "M4A", "AAC", "WAV", "MP4", "MOV"]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                BMOBezelView {
                    VStack(spacing: 12) {
                        Image(systemName: "square.and.arrow.down.fill")
                            .font(.system(size: 44, weight: .bold))
                            .foregroundStyle(Color.bmoActionBlue)

                        Text("BMO Vault Media Import")
                            .font(.system(.title, design: .rounded, weight: .black))

                        Text("Choose owned local files from Files. Originals stay untouched.")
                            .font(.subheadline.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Color.bmoScreenInk.opacity(0.72))

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 10)], spacing: 10) {
                            ForEach(supportedExtensions, id: \.self) { item in
                                Text(item)
                                    .font(.caption.weight(.black))
                                    .padding(.vertical, 8)
                                    .frame(maxWidth: .infinity)
                                    .background(Color.bmoYellow, in: Capsule())
                                    .foregroundStyle(.black)
                            }
                        }
                    }
                }

                Button {
                    isFileImporterPresented = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "plus.rectangle.on.folder")
                        Text(viewModel.isImporting ? "Importing" : "Import Local Media from Files")
                    }
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.bmoActionBlue, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.black.opacity(0.78), lineWidth: 4)
                    )
                    .foregroundStyle(.black)
                    .shadow(color: .black.opacity(0.38), radius: 0, x: 0, y: 6)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isImporting)

                if viewModel.isImporting {
                    HStack(spacing: 12) {
                        ProgressView()
                            .tint(Color.bmoYellow)
                        Text("Copying into the vault")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .roundedHUD()
                }

                if let report = viewModel.lastImportReport {
                    ImportReportView(report: report)
                }

                Spacer(minLength: 0)
            }
            .padding(18)
            .padding(.bottom, 96)
        }
        .background(Color.bmoDeepBackground.ignoresSafeArea())
        .navigationTitle("Import")
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: UTType.bmoSupportedMediaTypes,
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                viewModel.importFiles(from: urls)
            case .failure(let error):
                viewModel.recordImportFailure(error)
            }
        }
    }
}

private struct ImportReportView: View {
    let report: MediaImportReport

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: report.failureCount > 0 ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                    .foregroundStyle(report.failureCount > 0 ? Color.bmoYellow : Color.bmoGreenButton)

                Text(report.summary)
                    .font(.headline.weight(.black))

                Spacer()
            }

            if !report.imported.isEmpty {
                reportRow(title: "Imported", count: report.importedCount, color: .bmoGreenButton)
                ImportedMediaListView(title: "Saved To Vault", mediaFiles: report.imported)
            }

            if !report.duplicates.isEmpty {
                reportRow(title: "Skipped duplicates", count: report.duplicateCount, color: .bmoYellow)
                ImportedMediaListView(title: "Already In Vault", mediaFiles: report.duplicates)
            }

            ForEach(report.failures) { failure in
                VStack(alignment: .leading, spacing: 4) {
                    Text(failure.sourceName)
                        .font(.subheadline.weight(.bold))
                    Text(failure.reason)
                        .font(.caption)
                        .foregroundStyle(Color.bmoCream.opacity(0.72))
                }
                .padding(.top, 4)
            }
        }
        .roundedHUD()
    }

    private func reportRow(title: String, count: Int, color: Color) -> some View {
        HStack {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
            Text(title)
            Spacer()
            Text("\(count)")
                .font(.caption.monospacedDigit().weight(.black))
        }
        .font(.subheadline.weight(.semibold))
    }
}

private struct ImportedMediaListView: View {
    let title: String
    let mediaFiles: [MediaFile]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.black))
                .foregroundStyle(Color.bmoCream.opacity(0.72))

            ForEach(mediaFiles) { media in
                HStack(spacing: 10) {
                    Image(systemName: media.isVideo ? "film.fill" : "waveform")
                        .font(.headline.weight(.black))
                        .frame(width: 32, height: 32)
                        .background(Color.bmoActionBlue, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .foregroundStyle(.black)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(media.displayTitle)
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)

                        Text("\(media.fileExtension.uppercased()) • \(media.durationText)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.bmoCream.opacity(0.66))
                    }

                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(Color.bmoDeepBackground.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(.top, 4)
    }
}

#if DEBUG_PREVIEWS
#Preview {
    NavigationStack {
        ImportView()
            .environmentObject(LibraryViewModel())
    }
}

#endif
