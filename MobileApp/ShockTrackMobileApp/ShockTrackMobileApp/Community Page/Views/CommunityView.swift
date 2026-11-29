//
//  CommunityView.swift
//  ShockTrack
//
//  Created by Nicholas Sullivan on 2025-10-30.
//

import SwiftUI
internal import FirebaseAuth
import FirebaseFirestore
import FirebaseAuthSwiftUI
import FirebaseStorage

struct CommunityView: View {
    @Environment(AuthService.self) private var authService
    @State private var vm = CommunityPostsViewModel()
    @State private var showMineOnly = false

    private var visiblePosts: [CommunityPost] {
        guard showMineOnly, let uid = authService.currentUser?.uid else { return vm.posts }
        return vm.posts.filter { $0.ownerUid == uid }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Filter", selection: $showMineOnly) {
                        Text("All Posts").tag(false)
                        Text("My Posts").tag(true)
                    }
                    .pickerStyle(.segmented)

                    if visiblePosts.isEmpty {
                        ContentUnavailableView(
                            showMineOnly ? "You haven't posted yet" : "No posts yet",
                            systemImage: "text.bubble"
                        )
                    }

                    ForEach(visiblePosts) { post in
                        CommunityPostCard(post: post)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("ShockTrack Community")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 8) {
                        Image("ShockTrack Transparent")
                            .resizable()
                            .foregroundStyle(Theme.brand)
                            .frame(width: 30, height: 30)
                        Text("ShockTrack Community").font(.title3.bold())
                    }
                }
                .sharedBackgroundVisibility(.hidden)
                
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(destination: CreatePostView()) {
                        Image(systemName: "square.and.pencil")
                    }
                    .accessibilityLabel("New post")
                }
            }
        }
        .onAppear { vm.start() }
        .onDisappear { vm.stop() }
    }
}
