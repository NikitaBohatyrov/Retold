import DesignSystem
import Domain
import PhotosUI
import Publishing
import SwiftUI

/// The cover, title and tone of a book, new or old.
struct BookDetailsView: View {
    @State private var viewModel: BookDetailsViewModel
    @State private var pickedPhoto: PhotosPickerItem?

    init(viewModel: BookDetailsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        Form {
            Section {
                CoverView(
                    title: viewModel.title, author: viewModel.author, style: viewModel.cover, photo: viewModel.photo
                )
                .clipShape(.rect(cornerRadius: 4)).shadow(color: .black.opacity(0.25), radius: 10, y: 6)
                .frame(maxWidth: 180).frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section {
                TextField("Title", text: $viewModel.title)
                TextField("Author", text: $viewModel.author).textContentType(.name)
            }
            Section("Cover") {
                ClothPicker(selection: $viewModel.cover)
                PhotosPicker(
                    viewModel.photo == nil ? "Add a photo" : "Change the photo", selection: $pickedPhoto,
                    matching: .images
                )
                if viewModel.photo != nil {
                    Button("Remove the photo", systemImage: "trash", role: .destructive, action: viewModel.removePhoto)
                }
            }
            Section {
                Picker("Tone", selection: $viewModel.tone) {
                    ForEach(Tone.allCases) { Text($0.name).tag($0) }
                }
            } footer: { Text(viewModel.toneNote) }
        }
        .navigationTitle(viewModel.isNew ? "New book" : "Cover and title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: viewModel.cancel) }
            ToolbarItem(placement: .confirmationAction) {
                Button(viewModel.saveTitle) { Task { await viewModel.save() } }.disabled(!viewModel.canSave)
            }
        }
        .onChange(of: pickedPhoto) { _, item in
            Task { await viewModel.setPhoto { try await item?.loadTransferable(type: Data.self) } }
        }
        .alert("Something went wrong", isPresented: $viewModel.isShowingError) {} message: { Text(viewModel.error) }
    }
}
