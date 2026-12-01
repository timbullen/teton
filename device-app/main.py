"""
The Teton device app.

A QR-code-based Wi-Fi provisioning application.
"""

from __future__ import annotations
import json
import subprocess
import platform
from enum import Enum, auto
import base64

import cv2
from cryptography.hazmat.primitives.ciphers.aead import AESGCM


# Shared encryption key shared across configurator and device apps
SHARED_KEY = 'swkdHWadpK1MHZOHEVkLqzLPXVQCrKTptdVGyavsx_M'


class State(Enum):
    IDLE = auto()
    PROVISIONING = auto()
    CONNECTING = auto()
    SUCCESS = auto()
    FAIL = auto()


def transition(current: State, new: State) -> State:
    """Print and perform a state transition."""
    print(f"\nState transition: {current.name} -> {new.name}")
    return new


def scan_for_qr_code(frame, detector) -> str | None:
    """
    Processes a single webcam frame and attempts to decode a QR code.

    :return: QR code payload if successfully decoded, otherwise None.
    """

    data, _, _ = detector.detectAndDecode(frame)

    return data if data else None


def decode_payload(payload: str) -> tuple[str, str]:
    """
    Decrypts and decodes the JSON QR payload into SSID and password.
    """

    try:
        decrypted = decrypt_payload(payload)
    except Exception as e:
        raise RuntimeError(
            "Failed to decrypt QR code payload"
        ) from e

    try:
        creds = json.loads(decrypted)
    except json.JSONDecodeError as e:
        raise RuntimeError(
            "Received QR code payload was not valid JSON."
        ) from e

    for key in ("ssid", "password"):
        if key not in creds:
            raise KeyError(
                f'Received QR code payload missing required key "{key}"'
            )

        if not creds[key] or creds[key] == "":
            raise ValueError(
                f'Received QR code payload with empty key "{key}"'
            )

    return str(creds["ssid"]), str(creds["password"])


def decrypt_payload(qr_payload: str) -> str:
    """
    Performs a symmetric decryption of the QR code payload using the pre-shared key between device and configurator.

    :param qr_payload: The encrypted raw payload from the QR code
    :return: The decrypted string from the payload
    """

    envelope = json.loads(qr_payload)

    # Check basic API versioning scheme
    if envelope.get('v') != 1:
        raise ValueError("Unsupported payload version")

    encrypted = base64.urlsafe_b64decode(
        envelope['data'] + '=' * (-len(envelope['data']) % 4)
    )

    # Dart concatenates nonce + ciphertext + authentication tag.
    nonce = encrypted[:12]
    ciphertext = encrypted[12:]

    key = base64.urlsafe_b64decode(
        SHARED_KEY + '=' * (-len(SHARED_KEY) % 4)
    )

    plaintext = AESGCM(key).decrypt(
        nonce,
        ciphertext,
        None,
    ).decode("utf-8")

    return plaintext


def connect_to_wifi(ssid: str, password: str) -> bool:
    """
    Attempts to connect to the specified Wi-Fi network. Supports both MacOS and Ubuntu.
    """

    system = platform.system()

    try:
        if system == "Darwin":  # macOS
            command = [
                "networksetup",
                "-setairportnetwork",
                "en0",
                ssid,
                password
            ]

        elif system == "Linux":  # Ubuntu / NetworkManager
            command = [
                "nmcli",
                "device",
                "wifi",
                "connect",
                ssid,
                "password",
                password
            ]

        else:
            print(f"Unsupported operating system: {system}")
            return False

        result = subprocess.run(
            command,
            capture_output=True,
            text=True,
            timeout=20
        )

        if result.returncode == 0:
            print(f"Successfully connected to {ssid}")
            return True

        print(f"Failed to connect to {ssid}")
        print(result.stderr or result.stdout)
        return False

    except subprocess.TimeoutExpired:
        print("Wi-Fi connection attempt timed out")
        return False

    except FileNotFoundError as e:
        print(f"Required system utility not found: {e}")
        return False


def main():
    """
    Runs the Teton device state machine loop.
    """

    cap = cv2.VideoCapture(0)

    if not cap.isOpened():
        print("Error: Could not access webcam. Ensure you have given this application permission to access the webcam.")
        return

    detector = cv2.QRCodeDetector()

    state = State.IDLE

    ssid = None
    password = None

    print("\n================================")
    print("       TETON DEVICE APP")
    print("================================")

    print("\nState: IDLE")

    try:
        while True:

            # ---------------------------------
            # IDLE
            # ---------------------------------

            if state == State.IDLE:
                command = input("Press ENTER to begin provisioning (or q to quit): ")

                if command.strip().lower() == "q":
                    break

                state = transition(
                    state,
                    State.PROVISIONING
                )

                print("Searching for QR code...")

            # ---------------------------------
            # PROVISIONING
            # ---------------------------------

            elif state == State.PROVISIONING:
                ret, frame = cap.read()

                if not ret:
                    print("Error: Failed to capture frame.")

                    state = transition(
                        state,
                        State.FAIL
                    )
                    continue

                # Display unmodified webcam feed
                cv2.imshow("Teton Provisioning", frame)

                # Detect QR code
                payload = scan_for_qr_code(frame, detector)

                key = cv2.waitKey(1) & 0xFF

                if key == ord("q"):
                    break

                if payload is not None:
                    cv2.destroyWindow("Teton Provisioning")

                    print("QR code detected!")

                    try:
                        ssid, password = decode_payload(payload)
                        print(f"Decoded SSID: {ssid}")

                        state = transition(
                            state,
                            State.CONNECTING
                        )

                    except (RuntimeError, KeyError, ValueError) as e:
                        print(f"Invalid QR payload: {e}")

                        state = transition(
                            state,
                            State.FAIL
                        )

                        print("Press ENTER to retry.")

            # ---------------------------------
            # CONNECTING
            # ---------------------------------

            elif state == State.CONNECTING:
                print(f"Connecting to Wi-Fi network: {ssid}")

                success = connect_to_wifi(ssid, password)

                if success:
                    state = transition(
                        state,
                        State.SUCCESS
                    )

                    print("\nWi-Fi provisioning successful!")

                else:
                    state = transition(
                        state,
                        State.FAIL
                    )

                    print("\nWi-Fi provisioning failed.")

            # ---------------------------------
            # SUCCESS
            # ---------------------------------

            elif state == State.SUCCESS:
                print("\nDevice successfully provisioned.")
                print("Application finished.")
                break

            # ---------------------------------
            # FAIL
            # ---------------------------------

            elif state == State.FAIL:
                command = input("Press ENTER to retry (or q to quit): ")

                if command.strip().lower() == "q":
                    break

                ssid = None
                password = None

                state = transition(
                    state,
                    State.PROVISIONING
                )

                print("Searching for QR code...")

    finally:
        cap.release()
        cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
