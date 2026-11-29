//
//  CommunityPostCard.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//
import SwiftUI
internal import FirebaseAuth
import FirebaseFirestore
import FirebaseAuthSwiftUI
import FirebaseStorage

struct CommunityPostCard: View {
    let post: CommunityPost
    @Environment(AuthService.self) private var authService
    @State private var isUpdating = false

    private var userID: String? { authService.currentUser?.uid }
    private var isLiked: Bool { userID.map { post.isLiked(by: $0) } ?? false }
    private var isViewed: Bool { userID.map { post.isViewed(by: $0) } ?? false }
    private var hasCommented: Bool { userID.map { post.hasCommented(by: $0) } ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink(destination: CommunityPostDetail(post: post)) {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(post.title).font(.headline)
                        Text(post.car).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Text(post.content)
                        .font(.subheadline)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)

                    Image(post.assetImageName ?? "RX7")
                        .resizable()
                        .scaledToFill()
                        .frame(height: 190)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 18) {
                Button(action: toggleLike) {
                    Label("\(post.likeCount)", systemImage: isLiked ? "heart.fill" : "heart")
                        .foregroundStyle(isLiked ? .red : .secondary)
                }
                .buttonStyle(.plain)
                .disabled(userID == nil || isUpdating)
                .accessibilityLabel(isLiked ? "Unlike, \(post.likeCount) likes" : "Like, \(post.likeCount) likes")

                NavigationLink(destination: CommunityPostDetail(post: post)) {
                    Label("\(post.comments ?? 0)", systemImage: hasCommented ? "text.bubble.fill" : "text.bubble")
                        .foregroundStyle(hasCommented ? .green : .secondary)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(hasCommented ? "Comments, \(post.comments ?? 0), you commented" : "Comments, \(post.comments ?? 0)")

                Label("\(post.viewCount)", systemImage: isViewed ? "eye.fill" : "eye")
                    .foregroundStyle(isViewed ? Theme.brand : .secondary)

                Spacer()
            }
            .font(.subheadline)
        }
        .cardStyle()
    }

    private func toggleLike() {
        guard let userID, !isUpdating else { return }
        isUpdating = true
        Task {
            defer { isUpdating = false }
            do {
                try await CommunityPostService().setLike(!isLiked, on: post, userID: userID)
            } catch {
                print("Like toggle failed: \(error)")
            }
        }
    }
}
