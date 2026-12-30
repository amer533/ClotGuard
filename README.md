# ClotGuard

A Flutter mobile health-awareness prototype developed for the MotionSense AI Challenge, where the team earned second place among Jordanian universities. It combines smartphone motion sensing, activity classification and sedentary-behavior monitoring to encourage movement.

## Core idea

Rather than relying only on manual activity input, the prototype includes a machine-learning pipeline that processes accelerometer and gyroscope samples and predicts six activity classes: walking, walking upstairs, walking downstairs, sitting, standing and lying down.

## Architecture

```mermaid
flowchart TD
 A[Motion sensors or simulated source] --> B[Preprocessing and sample windows]
 B --> C[Feature extraction]
 C --> D[Classic ML classifier]
 D --> E[Activity label and confidence]
 E --> F[Activity monitoring and movement guidance]
```

| Component | Responsibility |
|---|---|
| `lib/domain/` | Activity labels and user preferences |
| `lib/ml/` | Preprocessing, feature extraction, classifier and model integration |
| `lib/services/` | Sensor interfaces, local logging, preferences and risk guidance |
| `lib/screens/` | Mobile interface and activity reports |
| `assets/ml/` | Bundled classifier model data |

The ML pipeline exposes prediction callbacks with a label, confidence and timestamp. Sensor adapters provide a common interface for real and simulated samples. Local services support activity summaries, sedentary streak tracking and movement guidance.

## Technology

Flutter, Dart, sensors_plus, shared_preferences, fl_chart, and a bundled classical machine-learning model.

## Running locally

With Flutter installed (Dart SDK compatible with `^3.9.0`), run:

```sh
flutter pub get
flutter run
```

Use a compatible physical device for real sensor measurements. Current build and device behavior have not been revalidated for this documentation update.

## Scope and limitations

This is a competition prototype, not a clinically validated medical device. Its activity predictions and risk indicators are intended for general awareness, not diagnosis or estimation of an individual's blood-clot risk. No clinical effectiveness or independently verified model accuracy is claimed.
