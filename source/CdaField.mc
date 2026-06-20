using Toybox.Activity;
using Toybox.Lang;
using Toybox.Math;
using Toybox.UserProfile;
using Toybox.WatchUi;

//! Estimate CdA from the rider's current power balance.
//! The field uses power, speed, altitude, elapsed distance, and profile weight.
class CdaField extends WatchUi.SimpleDataField {
    private const G = 9.80665;
    private const RHO_SEA_LEVEL = 1.225;
    private const MIN_SPEED_MPS = 4.0;
    private const MIN_POWER_W = 50;
    private const DEFAULT_BIKE_MASS_KG = 8.0;
    private const DEFAULT_CRR = 0.004;
    private const DEFAULT_DRIVETRAIN_EFFICIENCY = 0.975;
    private const DEFAULT_FILTER_ALPHA = 0.25;
    private const MIN_DISTANCE_STEP_M = 1.0;
    private const MIN_TIME_STEP_S = 0.5;

    private var _lastTimeMs as Number? = null;
    private var _lastDistanceM as Float? = null;
    private var _lastAltitudeM as Float? = null;
    private var _lastSpeedMps as Float? = null;
    private var _filteredCda as Float? = null;
    private var _profileWeightKg as Float = 0.0;

    function initialize() {
        SimpleDataField.initialize();
        label = "CdA";

        var profile = UserProfile.getProfile();
        if (profile != null && profile.weight != null) {
            _profileWeightKg = profile.weight * 1.0;
        }
    }

    function compute(info as Info) as Numeric or Duration or String or Null {
        if (info == null) {
            return null;
        }

        if (info.currentPower == null || info.currentSpeed == null || info.elapsedDistance == null || info.altitude == null || info.timerTime == null) {
            return null;
        }

        var speedMps = info.currentSpeed;
        var powerW = info.currentPower;
        var distanceM = info.elapsedDistance;
        var altitudeM = info.altitude;
        var timeMs = info.timerTime;

        if (speedMps < MIN_SPEED_MPS || powerW < MIN_POWER_W) {
            _cacheSample(timeMs, distanceM, altitudeM, speedMps);
            return null;
        }

        var dtS as Float? = null;
        var ddM as Float? = null;
        var daM as Float? = null;
        if (_lastTimeMs != null && _lastDistanceM != null && _lastAltitudeM != null) {
            dtS = ((timeMs - _lastTimeMs) as Float) / 1000.0;
            ddM = distanceM - _lastDistanceM;
            daM = altitudeM - _lastAltitudeM;
        }

        _cacheSample(timeMs, distanceM, altitudeM, speedMps);

        if (dtS == null || ddM == null || daM == null || dtS < MIN_TIME_STEP_S || ddM < MIN_DISTANCE_STEP_M) {
            return _filteredCda;
        }

        var massKg = _getMassKg();
        var grade = daM / ddM;
        var accelMps2 = 0.0;
        if (_lastSpeedMps != null) {
            accelMps2 = (speedMps - (_lastSpeedMps as Float)) / dtS;
        }
        var airDensity = _estimateAirDensity(altitudeM);

        // Power balance:
        // P = aero + rolling + gravity + acceleration
        // Solve for CdA using the current sample window.
        var effectivePower = powerW * DEFAULT_DRIVETRAIN_EFFICIENCY;
        var rollingPower = massKg * G * DEFAULT_CRR * speedMps;
        var gravityPower = massKg * G * grade * speedMps;
        var accelPower = massKg * accelMps2 * speedMps;
        var aeroPower = effectivePower - rollingPower - gravityPower - accelPower;

        if (aeroPower <= 0.0 || airDensity <= 0.0) {
            return _filteredCda;
        }

        var cda = (2.0 * aeroPower) / (airDensity * Math.pow(speedMps, 3));

        if (cda <= 0.0 || cda > 2.0) {
            return _filteredCda;
        }

        if (_filteredCda == null) {
            _filteredCda = cda;
        } else {
            _filteredCda = (_filteredCda * (1.0 - DEFAULT_FILTER_ALPHA)) + (cda * DEFAULT_FILTER_ALPHA);
        }

        return _filteredCda;
    }

    private function _cacheSample(timeMs as Number, distanceM as Float, altitudeM as Float, speedMps as Float) as Void {
        _lastTimeMs = timeMs;
        _lastDistanceM = distanceM;
        _lastAltitudeM = altitudeM;
        _lastSpeedMps = speedMps;
    }

    private function _getMassKg() as Float {
        var riderMassKg = _profileWeightKg;
        if (riderMassKg <= 0.0) {
            riderMassKg = 75.0;
        }

        return riderMassKg + DEFAULT_BIKE_MASS_KG;
    }

    private function _estimateAirDensity(altitudeM as Float) as Float {
        // A lightweight density estimate is enough for a field display.
        var rho = RHO_SEA_LEVEL * Math.pow(2.718281828459045, (-altitudeM / 8500.0));
        if (rho < 0.8) {
            rho = 0.8;
        } else if (rho > 1.3) {
            rho = 1.3;
        }
        return rho;
    }
}
