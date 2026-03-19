package com.smarthealth.model;

import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;
import java.time.LocalDateTime;

@Document(collection = "ai_alerts")
public class AiAlert extends Alert {

    @DBRef
    private Doctor assignedDoctor;

    // "PENDING", "APPROVED", "REJECTED"
    private String status;

    private LocalDateTime reviewedAt;
    private String doctorNote;

    public AiAlert() {}

    public AiAlert(Patient patient, String severity,
                   String message, Doctor assignedDoctor) {
        super(patient, severity, message, "AI");
        this.assignedDoctor = assignedDoctor;
        this.status         = "PENDING";
    }

    public void approve(String note) {
        this.status     = "APPROVED";
        this.doctorNote = note;
        this.reviewedAt = LocalDateTime.now();
    }

    public void reject(String note) {
        this.status     = "REJECTED";
        this.doctorNote = note;
        this.reviewedAt = LocalDateTime.now();
    }

    public Doctor getAssignedDoctor()                    { return assignedDoctor; }
    public void setAssignedDoctor(Doctor d)              { this.assignedDoctor = d; }
    public String getStatus()                            { return status; }
    public void setStatus(String status)                 { this.status = status; }
    public LocalDateTime getReviewedAt()                 { return reviewedAt; }
    public void setReviewedAt(LocalDateTime reviewedAt)  { this.reviewedAt = reviewedAt; }
    public String getDoctorNote()                        { return doctorNote; }
    public void setDoctorNote(String doctorNote)         { this.doctorNote = doctorNote; }
}