# Teton Technical Assessment

This is my lightweight implementation of a working provisioning flow to connect a Teton device to a Wi-Fi network.
It operates using a mobile phone as the configurator running a Flutter application and a Laptop (in my case a MacBook) as the device being configured running a Python application.
The data transfer is achieved using QR code with an encrypted payload.

## Design Philosophies

 - This project aims to fulfil the requirements of the assignment using the simplest and lightest-touch design available. It has some pros, and several cons, and I am happy to talk more about these in the interview.
 - Since it was not specified in the assessment, I have avoided assuming any hardware or peripheral specifications/constraints of the Teton devices themselves.
 - As I only possess a phone and a laptop, using a second laptop as the configurator was not an available option.

## Q&A's

### Communication channel selection and trade-offs

I chose optical QR-code communication, with the configurator app displaying a QR code that is read by the device's webcam.
Since to fulfil the base requirements of the assessment only one-way data transfer is required, this seemed the simplest way to transfer raw data from the configurator to the device.

The main trade-offs are convenience and scalability.
QR codes require line of sight and close physical proximity between the configurator and device, and although this does introduce physical security to the provisioning process, it means it is inherently a one-to-one process.
This is less convenient and scales worse than a wireless provisioning protocol, but offers a simple and reliable way to transfer a small amount of data without relying on any existing network infrastructure.
However, if the same QR code could be used across devices, it has the potential to speed up the overall process if multiple devices are to be configured with the same credentials at the same time.

Another trade-off is the lack of two-way communication.
This means that the encryption method cannot use some form of handshake process for added security, and it also means that we cannot display real-time feedback to the user on the configurator.
For these reasons I would not select this as the main provisioning method in a large-scale production environment.
Especially if the configurator was meant to be used by non-technical people, the ability to display basic diagnostic information back to the user to confirm the connection or provide a descriptive error would be incredibly valuable.

### Credential protection in transit

Wi-Fi credentials are encrypted in the configurator application using AES-256-GCM and a 256-bit pre-shared symmetric key, which is also held by the device application.
A randomly generated nonce is used for each encryption operation.
The resulting QR code contains the nonce, encrypted payload and authentication tag, rather than the plaintext credentials.
The device uses the shared key to decrypt and authenticate the payload before using the recovered credentials.

This simple approach provides the confidentiality and integrity required by the assessment requirements.
Modified or incorrectly encrypted payloads are rejected and the shared key is not transmitted as part of the QR code.

If this approach was extended to a production deployment, I would use unique device-specific key pairs, since a shared key embedded in application code could be extracted and then used to compromise other devices.
This would mean that the device's public key would have to be transmitted to the configurator somehow before provisioning each device.
This would probably be best achieved with a small QR code sticker that is placed on each of the devices in the manufacturing process, that the configurator can scan and read the device's public key from.

### Scaling to 200 devices in a hospital wing

The current implementation is designed for provisioning one device at a time, but could be optimised to improve scalability.

The current implementation with a shared key actually scales quite well because since if the same key would be used across the 200 devices, this means that the same QR code could be generated once and then shown to all the devices.
This would mean the provisioning time per device could only take a few seconds.

However, using a common shared key introduces the security risks we outlined earlier, so if a unique key-pair per device was used, this would mean each device would need to be shown a unique QR code.
This means there has to be an exchange of the device's public key to the configurator prior to the QR code generation (possibly by scanning a small label on the device), and so the time per device would increase to maybe ~20 seconds per device, which isn't too bad.
The configurator app could also be optimised such that the user only had to enter the Wi-Fi credentials once and then they are saved and reused to provision successive devices.
It could also be optimised to perform provisioning in batches, possibly tracking the public keys of multiple devices concurrently.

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

