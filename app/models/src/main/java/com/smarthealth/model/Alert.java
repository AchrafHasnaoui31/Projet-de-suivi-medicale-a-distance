package com.smarthealth.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;
import java.time.LocalDateTime;

@Document(collection = "alerts")
public class Alert {

    @Id
    private String alertId;

    @DBRef
    private Patient patient;

    private String severity; // "LOW", "MEDIUM", "HIGH"
    private String message;
    private String triggeredBy; // "DOCTOR" or "AI"
    private LocalDateTime createdAt;

    public Alert() {}

    public Alert(Patient patient, String severity,
                 String message, String triggeredBy) {
        this.patient     = patient;
        this.severity    = severity;
        this.message     = message;
        this.triggeredBy = triggeredBy;
        this.createdAt   = LocalDateTime.now();
    }

    public String getAlertId()                        { return alertId; }
    public void setAlertId(String alertId)            { this.alertId = alertId; }
    public Patient getPatient()                       { return patient; }
    public void setPatient(Patient patient)           { this.patient = patient; }
    public String getSeverity()                       { return severity; }
    public void setSeverity(String severity)          { this.severity = severity; }
    public String getMessage()                        { return message; }
    public void setMessage(String message)            { this.message = message; }
    public String getTriggeredBy()                    { return triggeredBy; }
    public void setTriggeredBy(String triggeredBy)    { this.triggeredBy = triggeredBy; }
    public LocalDateTime getCreatedAt()               { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
}