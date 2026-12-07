from datetime import timedelta
from pathlib import Path

import firebase_admin
from firebase_admin import credentials, firestore, storage


class FirebaseHelper:
    def __init__(
        self,
        bucket_name: str,
        credentials_path: str | Path,
        signed_url_minutes: int = 15,
    ):
        self.signed_url_lifetime = timedelta(minutes=signed_url_minutes)

        try:
            self.app = firebase_admin.get_app()
        except ValueError:
            self.app = firebase_admin.initialize_app(
                credentials.Certificate(str(credentials_path)),
                {"storageBucket": bucket_name},
            )

        self.bucket = storage.bucket(bucket_name, app=self.app)
        self.db = firestore.client(app=self.app)

    @staticmethod
    def create_session_id(user_id: str, filename: str) -> str:
        return f"{user_id}_{filename}"

    def _download_url(self, blob) -> str:
        return blob.generate_signed_url(
            version="v4",
            expiration=self.signed_url_lifetime,
            method="GET",
        )

    def upload_csv(self, file_path: str, user_id: str) -> dict:
        file = Path(file_path)

        if not file.is_file():
            raise FileNotFoundError(f"CSV not found: {file_path}")

        if file.suffix.lower() != ".csv":
            raise ValueError("File must be a CSV")

        if not user_id or user_id in (".", "..") or "/" in user_id or "\\" in user_id:
            raise ValueError("Invalid Firebase user ID")

        session_id = self.create_session_id(user_id, file.name)
        storage_path = f"users/{user_id}/sessions/{session_id}"

        blob = self.bucket.blob(storage_path)
        blob.upload_from_filename(
            str(file),
            content_type="text/csv",
            if_generation_match=0,
        )

        return {
            "sessionId": session_id,
            "storagePath": storage_path,
            "fileName": file.name,
            "downloadUrl": self._download_url(blob),
        }

    def get_user_logs(self, user_id: str) -> list[dict]:
        if not user_id or user_id in (".", "..") or "/" in user_id or "\\" in user_id:
            raise ValueError("Invalid Firebase user ID")

        prefix = f"users/{user_id}/sessions/"
        logs = []

        for blob in self.bucket.list_blobs(prefix=prefix):
            if not blob.name.lower().endswith(".csv"):
                continue

            session_id = blob.name.rsplit("/", 1)[-1]
            logs.append({
                "sessionId": session_id,
                "storagePath": blob.name,
                "fileName": session_id.removeprefix(f"{user_id}_"),
                "downloadUrl": self._download_url(blob),
            })

        return logs
    
    def download_user_log(self, user_id: str, session_id: str) -> bytes:
        if (
            not user_id
            or user_id in (".", "..")
            or "/" in user_id
            or "\\" in user_id
        ):
            raise ValueError("Invalid Firebase user ID")
        if (
            not session_id
            or "/" in session_id
            or "\\" in session_id
            or not session_id.startswith(f"{user_id}_")
            or not session_id.lower().endswith(".csv")
        ):
            raise ValueError("Invalid session ID")

        blob = self.bucket.blob(
            f"users/{user_id}/sessions/{session_id}"
        )
        if not blob.exists():
            raise FileNotFoundError(f"CSV session not found: {session_id}")

        return blob.download_as_bytes()