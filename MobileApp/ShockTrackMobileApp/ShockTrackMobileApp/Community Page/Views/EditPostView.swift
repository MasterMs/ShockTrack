//
//  EditPostView.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

import SwiftUI
internal import FirebaseAuth
import FirebaseFirestore
import FirebaseAuthSwiftUI
import FirebaseStorage

struct EditPostView: View {
    @Environment(AuthService.self) private var authService
    @Environment(\.dismiss) private var dismiss
    @State var post: CommunityPost
    
    var body: some View {
        Form {
            Section("Details") {
                TextField("Title", text: $post.title)
                TextField("Car", text: $post.car)
                TextField("Content", text: $post.content, axis: .vertical)
            }
            Section { Button("Save") { Task { await save() } }.disabled(authService.currentUser?.uid != post.ownerUid) }
        }
        .navigationTitle("Edit Post")
    }
    
    private func save() async {
        guard let uid = authService.currentUser?.uid else { return }
        do { try await CommunityPostService().updatePost(post, asUser: uid); await MainActor.run { dismiss() } } catch { print("Failed to save: \(error)") }
    }
}
