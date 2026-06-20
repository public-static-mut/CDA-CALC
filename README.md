# CdA Calc

Garmin Connect IQ data field for Edge 530 that estimates rider CdA from live power data.

## What it uses

- `currentPower`
- `currentSpeed`
- `elapsedDistance`
- `altitude`
- rider weight from `UserProfile`

## Model

This uses a basic power balance:

`P = aero + rolling + gravity + acceleration`

Then it solves for CdA:

`CdA = 2 * (P - rolling - gravity - acceleration) / (rho * v^3)`

Defaults used in code:

- bike mass: `8.0 kg`
- rolling resistance: `0.004`
- drivetrain efficiency: `0.975`
- low-speed cutoff: `4.0 m/s`

## Notes

- CdA will be noisy at low speeds, during accelerations, and on rough descents.
- Best results come from steady effort on flat or gently rolling roads.
- If the user profile weight is unavailable, the field falls back to `75 kg`.

## Build

Open the folder in the Garmin Connect IQ SDK / VS Code extension and build as a data field for `edge530`.
