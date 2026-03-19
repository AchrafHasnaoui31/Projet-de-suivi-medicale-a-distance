package com.smarthealth.model;

import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;

// ─── Doctor Alert ─────────────────────────────────────────────────────────────
// Sent to the doctor when an anomaly is detected
@Document(collection = "doctor_alerts")
public class DoctorAlert extends Alert {

    @DBRef
    private Doctor doctor;

    // Constructors
    public DoctorAlert() {}

    public DoctorAlert(Patient patient, SensorReading reading,
                       String severity, String message, Doctor doctor) {
        super(patient, reading, severity, message);
        this.doctor = doctor;
    }

    // Getters and Setters
    public Doctor getDoctor()                   { return doctor; }
    public void setDoctor(Doctor doctor)        { this.doctor = doctor; }
}
