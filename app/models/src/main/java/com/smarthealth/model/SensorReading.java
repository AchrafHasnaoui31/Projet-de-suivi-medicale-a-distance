package com.smarthealth.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;
import java.time.LocalDateTime;

@Document(collection = "sensor_readings")
public class SensorReading {

    @Id
    private String readingId;

    @DBRef
    private IoTDevice device;

    // Type: "bpm", "SpO2", "temp", "bloodpressure"
    private String type;
    private Double value;
    private LocalDateTime readAt;

    // Constructors
    public SensorReading() {}

    public SensorReading(IoTDevice device, String type, Double value) {
        this.device = device;
        this.type   = type;
        this.value  = value;
        this.readAt = LocalDateTime.now();
    }

    // Getters and Setters
    public String getReadingId()                        { return readingId; }
    public void setReadingId(String readingId)          { this.readingId = readingId; }

    public IoTDevice getDevice()                        { return device; }
    public void setDevice(IoTDevice device)             { this.device = device; }

    public String getType()                             { return type; }
    public void setType(String type)                    { this.type = type; }

    public Double getValue()                            { return value; }
    public void setValue(Double value)                  { this.value = value; }

    public LocalDateTime getReadAt()                    { return readAt; }
    public void setReadAt(LocalDateTime readAt)         { this.readAt = readAt; }
}
