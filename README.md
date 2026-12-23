# LARS Frontend

Ground-control application for the **Load Assisted Rotary Stabilising System** (LARS). The app runs on Windows and Android. The Android app name is **lars**, and the application ID is `com.fuselage.lars_frontend`.

The app talks to the operator over MAVLink on a Bluetooth serial connection. The hardware is called **operator** in the interface.

## Screens

### Connect

The app starts on the Connect page.

- The Fuselage logo is at the top left.
- **Load Assisted Rotary Stabilising System** is directly under the logo. The letters L, A, R, and S are highlighted.
- The connection area is below the vertical center of the screen.
- **Connect** opens the Bluetooth serial connection. The user does not choose a COM port or baud rate.
- **Mock connect** opens the ground page with preview readings, without the operator. These readings are marked as preview data.
- The status panel shows the link status, bytes received, heartbeats, vehicle IDs, and system state.
- Connection succeeds only after a HEARTBEAT from the operator arrives.
- The app waits up to 12 seconds for that heartbeat.
- A successful connection opens the Operator link page directly. There is no page-turning animation.

On a phone, the connection area has a maximum width of 280. On desktop, its maximum width is 500. **Mock connect** is shorter than **Connect**.

### Operator link

After connection, the ground page shows:

- **Operator link** in the header, the link status, and **Disconnect**.
- **MODE SELECTION**, with **AUTOMATIC MODE** and **MANUAL MODE**. Changing mode asks for confirmation.
- **BATTERY STATUS**, with six batteries, B1 to B6. **More Battery Details** opens Battery Diagnostics for all six packs. That page can scroll.
- **SYSTEM STATUS**, with the system state, calibration, mode, port, heartbeats, controller state, health faults, and named values such as `cpu_temp` and `bus_volt`.
- **THRUSTER CONTROL**, with four thrusters, T1 to T4. A thruster reporting 0 rpm is shown as **OFF** and highlighted in red.
- **SYSTEM ERROR LOG**, with **View All** to open the full list of messages.
- **EMERGENCY SHUTDOWN**. Shutdown asks for confirmation.
- After shutdown, **RESTART SYSTEM** opens a confirmation with four checkboxes. That dialog has a visible scrollbar on the left.

On mobile, **SYSTEM STATUS** has the same height as **BATTERY STATUS**. The error log takes 7 parts of the bottom row’s width, and the emergency shutdown panel takes 4 parts.

The LARS beam image is the background on the Connect page and the Operator link page.

### Phone orientation

The Android app uses landscape orientation. If the phone is held upright, the app asks the user to rotate it to landscape. The phone ground page can scroll.

## Connection and serial settings

On Windows, the app prefers serial ports identified as Bluetooth. If none are identified as Bluetooth, it tries the available serial ports and keeps the port that receives the operator heartbeat.

On Android, the app connects to paired Bluetooth devices through Bluetooth Classic's Serial Port Profile (SPP). It requests Bluetooth access when **Connect** is pressed and tries devices whose names contain T12 first. It keeps the connection that supplies the operator heartbeat. Android does not use the serial-port list that previously produced "This phone blocked the serial port list."

The Android Bluetooth connection requires a paired device that supports SPP. Bluetooth Low Energy devices require a different connection method. The serial baud rate applies to the serial interfaces; the Android Bluetooth socket does not set a baud rate.

| Setting | Value |
|---|---|
| Baud rate | 115200 |
| Data bits | 8 |
| Parity | None |
| Stop bits | 1 |
| Flow control | None |
| Protocol | MAVLink, common dialect |
| Packets sent by the app | MAVLink 2 |
| App system ID | 255 |
| App component ID | 190 |
| Heartbeat wait during connection | 12 seconds |
| Time before a heartbeat is no longer live | 2 seconds |

Pair the transmitter over Bluetooth before pressing **Connect**. Close other applications that are using the same serial port.

## MAVLink messages from the operator

Send binary MAVLink frames. Use MAVLink 2 so that `ESC_STATUS` can be received.

| Message | ID | Purpose in this app |
|---|---:|---|
| `HEARTBEAT` | 0 | Confirms the operator link and reports system state, operating mode, and armed state |
| `SYS_STATUS` | 1 | Reports sensor presence and health, used for sensor fault messages |
| `COMMAND_ACK` | 77 | Confirms emergency shutdown and restart commands |
| `BATTERY_STATUS` | 147 | Reports each of the six battery packs |
| `NAMED_VALUE_FLOAT` | 251 | Reports named readings such as `cpu_temp`, `bus_volt`, and `calibration` |
| `STATUSTEXT` | 253 | Adds messages to the system error log |
| `ESC_STATUS` | 291 | Reports RPM for the four thrusters |

### HEARTBEAT

Send the operator heartbeat about once per second.

- Use a system ID other than 255.
- Use a vehicle type other than 6 (`MAV_TYPE_GCS`). The app ignores its own ground-station heartbeat.
- `system_status = 4` (`MAV_STATE_ACTIVE`) is shown as **RUNNING** in green.
- `system_status = 6` (`MAV_STATE_EMERGENCY`) puts the ground page in the emergency shutdown state.
- In `base_mode`, flag 4 means automatic mode, and flag 64 means manual mode. Set one of these two flags.
- In `base_mode`, flag 128 means the controller is armed. The screen then shows **Controller Active**.

While the app is searching for the first operator heartbeat, it does not store the other telemetry messages. Continue sending telemetry after the heartbeat so the ground page receives the latest values.

### BATTERY_STATUS

- Battery `id` 0 appears as B1. Battery `id` 5 appears as B6.
- Cell and pack voltages are in millivolts. Set unused voltage entries to 65535.
- If individual cell voltages are supplied, the app adds the known cell voltages to obtain the pack voltage.
- If only the pack voltage is known, put it in the first voltage entry.
- `current_battery` is in centiamps. `-1` means unknown.
- `temperature` is in hundredths of a degree Celsius. `32767` means unknown.
- `battery_remaining` is from 0 to 100 percent. `-1` means unknown.

The battery card is designed to show **CHARGING** and a green shadow when current is negative. The current MAVLink conversion treats every negative `current_battery` value as unknown, so a negative current received from the operator does not currently mark that battery as charging.

### ESC_STATUS

Send `index = 0` and four RPM values for T1 to T4. RPM 0 is displayed as **OFF**.

### SYS_STATUS

A sensor fault is listed when that sensor is marked present and its health bit is clear. The checked sensors are the gyro, accelerometer, magnetometer, motor outputs, RC receiver, battery, and propulsion.

### STATUSTEXT

The text field holds up to 50 characters. Severity 0 to 4 is displayed in red. The app keeps the latest 200 text messages. Send each log entry as one message, because split text chunks are not joined.

### NAMED_VALUE_FLOAT

The name can contain at most 10 characters. A later value with the same name replaces the earlier value. The name `calibration` appears in the Calibration field.

## Commands sent to the operator

| Action | Message | Details |
|---|---|---|
| Automatic mode | `SET_MODE` | Sets automatic flag 4 and keeps the current armed flag |
| Manual mode | `SET_MODE` | Sets manual flag 64 and keeps the current armed flag |
| Emergency shutdown | `COMMAND_LONG` | Command 400, `MAV_CMD_COMPONENT_ARM_DISARM`, `param1 = 0` |
| Restart | `COMMAND_LONG` | Command 246, `MAV_CMD_PREFLIGHT_REBOOT_SHUTDOWN`, `param1 = 1` |

The displayed mode follows the next operator heartbeat. Shutdown and restart wait up to 2 seconds for `COMMAND_ACK`. Result 0 means the command was accepted.

## Project structure

| Path | Responsibility |
|---|---|
| `lib/main.dart` | Starts the app and requests landscape orientation |
| `lib/app.dart` | Creates the app, theme, and MAVLink link |
| `lib/features/connect/connect_screen.dart` | Connect page and navigation to the ground page |
| `lib/features/connect/fuselage_chrome.dart` | Background image and Fuselage logo |
| `lib/features/vehicle/vehicle_page.dart` | Operator link page, battery details, and confirmation dialogs |
| `lib/features/link/mavlink_link_service.dart` | Serial connection, MAVLink messages, and commands |
| `lib/features/link/vehicle_snapshot.dart` | Stored readings and display labels |
| `lib/features/link/preview_lars_link.dart` | Preview data used by Mock connect |
| `lib/core/layout/lars_layout.dart` | Screen-size checks for desktop, compact, and phone layouts |
| `third_party/flutter_libserialport` | Local serial-port package |
| `test/` | Widget, layout, MAVLink data, and page-turn geometry tests |

## Assets

- `assets/images/Suspended Yellow Load Stabilization Beam.png` is the background.
- `assets/images/fuselage_logo.png` is the Fuselage logo and app logo.

## Run on Windows

```powershell
cd C:\Users\AlexA\Downloads\lars_frontend
flutter pub get
flutter run -d windows
```

## Build the Android release APK

```powershell
cd C:\Users\AlexA\Downloads\lars_frontend
flutter pub get
$env:GRADLE_USER_HOME = "$env:USERPROFILE\.gradle"
flutter build apk --release
```

The APK is written to:

```text
build\app\outputs\flutter-apk\app-release.apk
```

Setting `GRADLE_USER_HOME` uses the Gradle files already stored for this Windows user. If the build uses a separate cache that does not contain Gradle, it may try to download Gradle and fail when the network connection times out.

## Tests and analysis

```powershell
flutter analyze
flutter test
```
