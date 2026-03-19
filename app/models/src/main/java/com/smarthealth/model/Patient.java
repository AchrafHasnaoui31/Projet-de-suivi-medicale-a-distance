package com.smarthealth.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;
import java.time.LocalDate;

@Document(collection = "patients")
public class Patient {

    @Id
    private String patientId;

    @DBRef
    private User user;

    @DBRef
    private MedicalFolder folder;

    private LocalDate birthDate;
    private String emergencyContact;

    // Constructors
    public Patient() {}

    public Patient(User user, MedicalFolder folder,
                   LocalDate birthDate, String emergencyContact) {
        this.user             = user;
        this.folder           = folder;
        this.birthDate        = birthDate;
        this.emergencyContact = emergencyContact;
    }

    // Getters and Setters
    public String getPatientId()                        { return patientId; }
    public void setPatientId(String patientId)          { this.patientId = patientId; }

    public User getUser()                               { return user; }
    public void setUser(User user)                      { this.user = user; }

    public Doctor getDoctor()                           { return doctor; }
    public void setDoctor(MedicalFolder folder)                { this.doctor = doctor; }

    public LocalDate getBirthDate()                     { return birthDate; }
    public void setBirthDate(LocalDate birthDate)       { this.birthDate = birthDate; }

    public String getEmergencyContact()                             { return emergencyContact; }
    public void setEmergencyContact(String emergencyContact)        { this.emergencyContact = emergencyContact; }
}
