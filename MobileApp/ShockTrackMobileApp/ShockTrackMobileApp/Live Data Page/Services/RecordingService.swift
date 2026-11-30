//
//  RecordingService.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-11-23.
//

internal import FirebaseAuth
import FirebaseFirestore

struct RecordingService {
    func save(_ details: RecordingDetails) throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw RecordingError.notSignedIn }
        let ref = Firestore.firestore()
            .collection("Recordings").document(uid)
            .collection("recording_details").document()
        try ref.setData(from: details)
    }

    func delete(_ recording: RecordingDetails) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw RecordingError.notSignedIn }
        guard let id = recording.id else { return }

        try await Firestore.firestore()
            .collection("Recordings").document(uid)
            .collection("recording_details").document(id)
            .delete()
    }
}
