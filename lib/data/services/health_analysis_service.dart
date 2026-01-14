class HealthAnalysisService {
  Map<String, String> analyzeHealthData({
    required int sys,
    required int dia,
    required int heart,
    required double temp,
  }) {
    Map<String, String> analysis = {};

    // Blood Pressure Analysis
    if (sys < 90 || dia < 60) {
      analysis['bloodPressure'] = 'Low Blood Pressure';
      analysis['bpStatus'] = 'Low';
      analysis['bpDescription'] = 'Your blood pressure is lower than normal. Consider consulting a doctor.';
    } else if (sys <= 120 && dia <= 80) {
      analysis['bloodPressure'] = 'Normal Blood Pressure';
      analysis['bpStatus'] = 'Normal';
      analysis['bpDescription'] = 'Your blood pressure is within the normal range. Great job!';
    } else if (sys <= 129 && dia <= 80) {
      analysis['bloodPressure'] = 'Elevated Blood Pressure';
      analysis['bpStatus'] = 'Elevated';
      analysis['bpDescription'] = 'Your blood pressure is elevated. Consider lifestyle changes.';
    } else if (sys <= 139 || dia <= 89) {
      analysis['bloodPressure'] = 'High Blood Pressure (Stage 1)';
      analysis['bpStatus'] = 'High';
      analysis['bpDescription'] = 'You have stage 1 hypertension. Consult a doctor.';
    } else {
      analysis['bloodPressure'] = 'High Blood Pressure (Stage 2)';
      analysis['bpStatus'] = 'High';
      analysis['bpDescription'] = 'You have stage 2 hypertension. Seek medical attention.';
    }

    // Heart Rate Analysis
    if (heart < 60) {
      analysis['heartRate'] = 'Low Heart Rate (Bradycardia)';
      analysis['hrStatus'] = 'Low';
      analysis['hrDescription'] = 'Your heart rate is lower than normal for adults.';
    } else if (heart <= 100) {
      analysis['heartRate'] = 'Normal Heart Rate';
      analysis['hrStatus'] = 'Normal';
      analysis['hrDescription'] = 'Your heart rate is within the normal range.';
    } else {
      analysis['heartRate'] = 'High Heart Rate (Tachycardia)';
      analysis['hrStatus'] = 'High';
      analysis['hrDescription'] = 'Your heart rate is higher than normal.';
    }

    // Temperature Analysis
    if (temp < 36.0) {
      analysis['temperature'] = 'Low Body Temperature (Hypothermia)';
      analysis['tempStatus'] = 'Low';
      analysis['tempDescription'] = 'Your body temperature is below normal. Seek medical attention if symptomatic.';
    } else if (temp <= 37.5) {
      analysis['temperature'] = 'Normal Body Temperature';
      analysis['tempStatus'] = 'Normal';
      analysis['tempDescription'] = 'Your body temperature is within the normal range.';
    } else if (temp <= 38.5) {
      analysis['temperature'] = 'Mild Fever';
      analysis['tempStatus'] = 'Elevated';
      analysis['tempDescription'] = 'You have a mild fever. Rest and stay hydrated.';
    } else {
      analysis['temperature'] = 'High Fever';
      analysis['tempStatus'] = 'High';
      analysis['tempDescription'] = 'You have a high fever. Consider consulting a doctor.';
    }

    return analysis;
  }
}