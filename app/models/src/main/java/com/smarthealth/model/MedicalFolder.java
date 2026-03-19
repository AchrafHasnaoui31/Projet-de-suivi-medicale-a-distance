package com.smarthealth.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;
import java.time.LocalDateTime;

@Document(collection = "medical_folders")
public class MedicalFolder {

    @Id
    private String folderId;

    @DBRef
    private Patient patient;

    @DBRef
    private Doctor doctor;

    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    // Constructors
    public MedicalFolder() {}

    public MedicalFolder(Patient patient, Doctor doctor) {
        this.patient   = patient;
        this.doctor    = doctor;
        this.createdAt = LocalDateTime.now();
        this.updatedAt = LocalDateTime.now();
    }

    // Getters and Setters
    public String getFolderId()                         { return folderId; }
    public void setFolderId(String folderId)            { this.folderId = folderId; }

    public Patient getPatient()                         { return patient; }
    public void setPatient(Patient patient)             { this.patient = patient; }

    public Doctor getDoctor()                           { return doctor; }
    public void setDoctor(Doctor doctor)                { this.doctor = doctor; }

    public LocalDateTime getCreatedAt()                         { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt)           { this.createdAt = createdAt; }

    public LocalDateTime getUpdatedAt()                         { return updatedAt; }
    public void setUpdatedAt(LocalDateTime updatedAt)           { this.updatedAt = updatedAt; }
}
