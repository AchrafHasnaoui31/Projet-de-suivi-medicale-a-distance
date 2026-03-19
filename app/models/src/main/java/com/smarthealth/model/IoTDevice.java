package com.smarthealth.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;

@Document(collection = "iot_devices")
public class IoTDevice {

    @Id
    private String deviceId;

    @DBRef
    private Patient patient;

    private String status;  // "active" or "inactive"

    // Constructors
    public IoTDevice() {}

    public IoTDevice(Patient patient,  String status) {
        this.patient = patient;
        this.status  = status;
    }

    // Getters and Setters
    public String getDeviceId()                     { return deviceId; }
    public void setDeviceId(String deviceId)        { this.deviceId = deviceId; }

    public Patient getPatient()                     { return patient; }
    public void setPatient(Patient patient)         { this.patient = patient; }


    public String getStatus()                       { return status; }
    public void setStatus(String status)            { this.status = status; }
}
