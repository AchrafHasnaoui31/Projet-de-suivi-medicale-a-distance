package com.smarthealth.model;

import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;

@Document(collection = "doctor_alerts")
public class DoctorAlert extends Alert {

    @DBRef
    private Doctor sentByDoctor;

    // null if doctor triggered manually
    @DBRef
    private AiAlert sourceAiAlert;

    // "SENT", "READ"
    private String deliveryStatus;

    public DoctorAlert() {}

    // Case 1: doctor triggers manually
    public DoctorAlert(Patient patient, String severity,
                       String message, Doctor sentByDoctor) {
        super(patient, severity, message, "DOCTOR");
        this.sentByDoctor   = sentByDoctor;
        this.sourceAiAlert  = null;
        this.deliveryStatus = "SENT";
    }

    // Case 2: created after AI alert approved
    public DoctorAlert(AiAlert aiAlert, Doctor sentByDoctor) {
        super(aiAlert.getPatient(), aiAlert.getSeverity(),
              aiAlert.getMessage(), "AI");
        this.sentByDoctor   = sentByDoctor;
        this.sourceAiAlert  = aiAlert;
        this.deliveryStatus = "SENT";
    }

    public Doctor getSentByDoctor()                      { return sentByDoctor; }
    public void setSentByDoctor(Doctor sentByDoctor)     { this.sentByDoctor = sentByDoctor; }
    public AiAlert getSourceAiAlert()                    { return sourceAiAlert; }
    public void setSourceAiAlert(AiAlert sourceAiAlert)  { this.sourceAiAlert = sourceAiAlert; }
    public String getDeliveryStatus()                    { return deliveryStatus; }
    public void setDeliveryStatus(String deliveryStatus) { this.deliveryStatus = deliveryStatus; }
}