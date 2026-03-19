package com.smarthealth.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;

@Document(collection = "doctors")
public class Doctor {

    @Id
    private String doctorId;

    @DBRef
    private User user;

    private String specialty;
    private String licenseNumber;

    // Constructors
    public Doctor() {}

    public Doctor(User user, String specialty, String licenseNumber) {
        this.user          = user;
        this.specialty     = specialty;
        this.licenseNumber = licenseNumber;
    }

    // Getters and Setters
    public String getDoctorId()                     { return doctorId; }
    public void setDoctorId(String doctorId)        { this.doctorId = doctorId; }

    public User getUser()                           { return user; }
    public void setUser(User user)                  { this.user = user; }

    public String getSpecialty()                    { return specialty; }
    public void setSpecialty(String specialty)      { this.specialty = specialty; }

    public String getLicenseNumber()                        { return licenseNumber; }
    public void setLicenseNumber(String licenseNumber)      { this.licenseNumber = licenseNumber; }
}
