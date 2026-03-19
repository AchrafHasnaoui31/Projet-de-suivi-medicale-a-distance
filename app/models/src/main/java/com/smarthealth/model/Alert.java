package com.smarthealth.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;
import java.time.LocalDateTime;

// ─── Base Alert ──────────────────────────────────────────────────────────────
@Document(collection = "alerts")
public class Alert {

    @Id
    private String alertId;

    @DBRef
    private Patient patient;

    @DBRef
    private SensorReading reading;

    // "low", "medium", "high"
    private String severity;
    private String message;
    private LocalDateTime createdAt;

    // Constructors
    public Alert() {}

    public Alert(Patient patient, SensorReading reading,
                 String severity, String message) {
        this.patient   = patient;
        this.reading   = reading;
        this.severity  = severity;
        this.message   = message;
        this.createdAt = LocalDateTime.now();
    }

    // Getters and Setters
    public String getAlertId()                      { return alertId; }
    public void setAlertId(String alertId)          { this.alertId = alertId; }

    public Patient getPatient()                     { return patient; }
    public void setPatient(Patient patient)         { this.patient = patient; }

    public SensorReading getReading()                       { return reading; }
    public void setReading(SensorReading reading)           { this.reading = reading; }

    public String getSeverity()                     { return severity; }
    public void setSeverity(String severity)        { this.severity = severity; }

    public String getMessage()                      { return message; }
    public void setMessage(String message)          { this.message = message; }

    public LocalDateTime getCreatedAt()                     { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt)       { this.createdAt = createdAt; }
}
