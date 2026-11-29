//
//  CommunityPostDetail.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

import SwiftUI
internal import FirebaseAuth
import FirebaseFirestore
import FirebaseAuthSwiftUI
import FirebaseStorage

struct CommunityPostDetail: View {
    let post: CommunityPost
    @Environment(AuthService.self) private var authService
    @State private var isUpdating = false
    
    @State private var commentsVM = CommentsViewModel()
    @State private var draft = ""
    @State private var isSending = false
    
    private var userID: String? { authService.currentUser?.uid }
    private var isViewed: Bool { userID.map { post.isViewed(by: $0) } ?? false }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(post.title).font(.largeTitle).bold()
                if let assetName = post.assetImageName {
                    Image(assetName)
                        .resizable()
                        .scaledToFit()
                        .cornerRadius(12)
                }
                Text(post.car).font(.headline)
                Text(post.content).font(.body)
                if authService.currentUser?.uid == post.ownerUid {
                    NavigationLink("Edit Post") { EditPostView(post: post) }
                        .buttonStyle(.borderedProminent)
                }
                
                Divider()
                
                Text("Comments").font(.headline)

                if commentsVM.comments.isEmpty {
                    Text("No comments yet").foregroundStyle(.secondary)
                }
                
                ForEach(commentsVM.comments) { comment in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(comment.authorName ?? "Anonymous")
                                .font(.subheadline).bold()
                            if let date = comment.createdAt {
                                Text(date, style: .relative)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if comment.authorUid == authService.currentUser?.uid {
                                Button(role: .destructive) {
                                    Task { try? await CommunityPostService().deleteComment(comment, from: post) }
                                } label: { Image(systemName: "trash").font(.caption) }
                            }
                        }
                        Text(comment.text).font(.body)
                    }
                }
            }.padding()
        }
        .safeAreaInset(edge: .bottom) { composer }
        .task {
            commentsVM.start(for: post)
            guard let userID, !isViewed else { return }
            try? await CommunityPostService().recordView(on: post, userID: userID)
        }
        .onDisappear { commentsVM.stop() }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var composer: some View {
        HStack {
            TextField("Add a comment", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .textFieldStyle(.roundedBorder)
            Button("Send") { send() }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
        }
        .padding()
        .background(.bar)
    }

    private func send() {
        guard let user = authService.currentUser else { return }
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        isSending = true
        Task {
            defer { isSending = false }
            do {
                try await CommunityPostService().addComment(
                    to: post, text: text, userID: user.uid, userName: user.displayName)
                draft = ""
            } catch {
                print("Comment failed: \(error)")
            }
        }
    }
}
