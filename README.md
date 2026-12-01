# Teton Technical Assessment

This is my lightweight implementation of a working provisioning flow to connect a Teton device to a Wi-Fi network.
It operates using a mobile phone as the configurator running a Flutter application and a Laptop (in my case a MacBook) as the device being configured running a Python application.
The data transfer is achieved using QR code with an encrypted payload.

## Design Philosophies

 - This project aims to fulfil the requirements of the assignment using the simplest and lightest-touch design available. It has some pros, and several cons, and I am happy to talk more about these in the interview.
 - Since it was not specified in the assessment, I have avoided assuming any hardware or peripheral specifications/constraints of the Teton devices themselves.
 - As I only possess a phone and a laptop, using a second laptop as the configurator was not an available option.

## Demo Video

I have recorded a screen recording video providing a working demonstration of this workflow.
I have uploaded this to Google Drive and a link for access has been emailed to you.

## Procedural Flow

```mermaid
sequenceDiagram
    autonumber

    actor Technician
    participant Flutter as Configurator Mobile App
    participant Python as Device App
    participant WiFi as Wi-Fi

    Note over Flutter,Python: Same 256-bit pre-shared secret key installed in both apps beforehand

    rect rgb(235, 245, 255)
        Note over Technician: 1. Credential entry and encryption

        Technician->>Flutter: Enter Wi-Fi SSID and password
        Flutter->>Flutter: Serialise credentials into JSON
        Flutter->>Flutter: Encrypt using AES-256-GCM with random 96-bit nonce
        Flutter->>Flutter: Generate QR containing version and encrypted payload
    end

    rect rgb(240, 250, 240)
        Note over Flutter,Python: 2. Optical transmission and decryption

        Technician->>Python: Enter device provisioning mode
        Python->>Python: Activate device camera and scan for QR code
        Flutter->>Python: Optical transmission of encrypted payload
        Python->>Python: Decode QR and parse payload
        Python->>Python: Decrypt using AES-256-GCM and shared key
        Python->>Python: Deserialise JSON and extract SSID and password

        rect rgb(255, 248, 230)
            Note over Python,WiFi: 3. Wi-Fi connection

            Python->>WiFi: Attempt connection using received credentials
            WiFi-->>Python: Connection result

            alt Connection successful
                Python-->>Technician: Print SUCCESS to terminal
            else Connection failed
                Python-->>Technician: Print FAIL to terminal along with any errors
            end
        end
    end
```

## Device App State Flow

```mermaid
stateDiagram-v2
    [*] --> IDLE

    IDLE --> PROVISIONING: Press ENTER
    IDLE --> [*]: Press q

    PROVISIONING --> PROVISIONING: No QR code detected
    PROVISIONING --> CONNECTING: QR detected and payload decrypted
    PROVISIONING --> FAIL: Camera error or invalid payload
    PROVISIONING --> [*]: Press q

    CONNECTING --> SUCCESS: Wi-Fi connection successful
    CONNECTING --> FAIL: Wi-Fi connection failed

    FAIL --> PROVISIONING: Press ENTER to retry
    FAIL --> [*]: Press q

    SUCCESS --> [*]
```

## How to Replicate

### Device App

The device application is written in Python (I used Python 3.9). For ease of review, I have left this as one singular `main.py` file.
The libraries used are specified in the `requirements.txt` file.

```shell
cd device-app/
python3 -m venv venv/
source venv/bin/activate
python3 -m pip install -r requirements.txt
python3 main.py
```

**Please note:** I am aware the assessment asked for replication in an Ubuntu environment, however as I only possess a MacBook, this would have necessitated using an Ubuntu virtual environment which then would have created issues with connecting my Macbook's peripherals through to the virtual env, and I suspect this is outside the scope of what the assessment was really asking for.
I have added a code branch which *should in theory* support replication on Ubuntu, however I have been unable to personally test this.

### Configurator App

The configurator application runs a Flutter mobile application. I personally tested this on iPhone, though Android should also work.
For ease of review, all functionality is inside the `lib/main.dart` file.

To replicate, first install Flutter on your machine using the [instructions here](https://docs.flutter.dev/install).

Then the app can be run via command line:

```shell
cd configurator-app/
flutter run lib/main.dart
```

