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

    private String type;    // e.g. "heart_rate", "SpO2", "temperature"
    private String status;  // "active" or "inactive"

    // Constructors
    public IoTDevice() {}

    public IoTDevice(Patient patient, String type, String status) {
        this.patient = patient;
        this.type    = type;
        this.status  = status;
    }

    // Getters and Setters
    public String getDeviceId()                     { return deviceId; }
    public void setDeviceId(String deviceId)        { this.deviceId = deviceId; }

    public Patient getPatient()                     { return patient; }
    public void setPatient(Patient patient)         { this.patient = patient; }

    public String getType()                         { return type; }
    public void setType(String type)                { this.type = type; }

    public String getStatus()                       { return status; }
    public void setStatus(String status)            { this.status = status; }
}
