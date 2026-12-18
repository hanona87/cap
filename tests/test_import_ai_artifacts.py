import hashlib
import json
import tempfile
import unittest
import zipfile
from pathlib import Path

from tools.import_ai_artifacts import (
    CLASSES_MEMBER,
    DECISION_MEMBER,
    LETTERBOX_MEMBER,
    MODEL_MEMBER,
    import_artifacts,
    load_verified_tflite,
)


class ImportArtifactsTests(unittest.TestCase):
    def build_package(self, path: Path, *, parity_status: str = "PASS") -> bytes:
        model = b"test tflite model"
        classes = json.dumps(
            [{"class_id": 0, "name": "person"}, {"class_id": 1, "name": "chair"}]
        ).encode()
        decision = json.dumps({"confidence_min": 0.35}).encode()
        letterbox = json.dumps(
            {"imgsz": 640, "nms": {"app_iou_threshold": 0.45}}
        ).encode()
        files = {
            CLASSES_MEMBER: classes,
            DECISION_MEMBER: decision,
            LETTERBOX_MEMBER: letterbox,
        }
        manifest = {
            "model_version_id": "test-version",
            "model_files": [
                {"archive_path": MODEL_MEMBER, "sha256": hashlib.sha256(model).hexdigest()}
            ],
            "files": [
                {"archive_path": name, "sha256": hashlib.sha256(data).hexdigest()}
                for name, data in files.items()
            ],
            "export_parity": {
                "tflite": {
                    "status": parity_status,
                    "layout": "NHWC",
                    "runtime_metadata": {
                        "inputs": [
                            {
                                "shape": [1, 640, 640, 3],
                                "dtype": "<class 'numpy.float32'>",
                            }
                        ]
                    },
                }
            },
        }
        with zipfile.ZipFile(path, "w") as archive:
            archive.writestr("package_manifest.json", json.dumps(manifest))
            archive.writestr(MODEL_MEMBER, model)
            for name, data in files.items():
                archive.writestr(name, data)
        return model

    def test_reads_only_parity_verified_and_hashed_tflite_package(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            package = Path(directory) / "artifacts.zip"
            model = self.build_package(package)

            model_bytes, manifest = load_verified_tflite(package)

            self.assertEqual(model, model_bytes)
            self.assertEqual(manifest["class_names"], ["person", "chair"])
            self.assertEqual(manifest["input_size"], 640)
            self.assertEqual(manifest["status"], "ready")

    def test_rejects_unverified_tflite_export(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            package = Path(directory) / "artifacts.zip"
            self.build_package(package, parity_status="NOT TESTED")

            with self.assertRaisesRegex(ValueError, "must pass independent runtime parity"):
                load_verified_tflite(package)

    def test_requires_explicit_confirmation_to_replace_an_installed_model(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            package = root / "artifacts.zip"
            app_dir = root / "app"
            model_path = app_dir / "assets" / "models" / "best.tflite"
            model_path.parent.mkdir(parents=True)
            model_path.write_bytes(b"existing model")
            model = self.build_package(package)

            with self.assertRaises(FileExistsError):
                import_artifacts(package, app_dir)
            self.assertEqual(model_path.read_bytes(), b"existing model")

            manifest_path = import_artifacts(package, app_dir, replace=True)
            self.assertEqual(model_path.read_bytes(), model)
            self.assertEqual(
                json.loads(manifest_path.read_text(encoding="utf-8"))["status"],
                "ready",
            )


if __name__ == "__main__":
    unittest.main()
