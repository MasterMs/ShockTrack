import uvicorn

from core.api import ShockTrackAPI
from core.config import get_settings
from core.csv_logger import CsvLogger
from core.firebaseHelper import FirebaseHelper
from core.joblibHelper import JoblibHelper
from core.parser import LineParser
from core.serial_manager import SerialManager
from core.ws_hub import WebSocketHub

settings = get_settings()

HEADER = [
    "timestamp", "acel_x", "acel_y", "acel_z",
    "gyro_x", "gyro_y", "gyro_z", "prediction",
]

ws_hub = WebSocketHub()
parser = LineParser()
logger = CsvLogger(log_dir=str(settings.log_dir), header=HEADER)
predictor = JoblibHelper(settings.model_path)

serial_mgr = SerialManager(
    port=settings.serial_port,
    baud=settings.baud_rate,
    retry_seconds=settings.retry_seconds,
    logger=logger,
    parser=parser,
    ws_hub=ws_hub,
    predictor=predictor,
)

firebase_helper = FirebaseHelper(
    bucket_name=settings.firebase_bucket,
    credentials_path=settings.firebase_cred_path,
    signed_url_minutes=settings.signed_url_minutes,
)

api = ShockTrackAPI(
    firebase_user=settings.firebase_user,
    serial_mgr=serial_mgr,
    firebase_helper=firebase_helper,
    dashboard_config=settings.public_config(),
)
app = api.app

if __name__ == "__main__":
    uvicorn.run(
        "pyTrack:app" if settings.reload else app,
        host=settings.server_host,
        port=settings.server_port,
        log_level=settings.log_level,
        reload=settings.reload,
    )