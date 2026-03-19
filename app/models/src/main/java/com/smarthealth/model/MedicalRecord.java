package com.smarthealth.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;
import java.time.LocalDateTime;

@Document(collection = "medical_records")
public class MedicalRecord {

    @Id
    private String recordId;

    @DBRef
    private MedicalFolder folder;

    private String type;   // e.g. "blood_test", "diagnosis", "prescription"
    private String value;
    private LocalDateTime recordedAt;

    // Constructors
    public MedicalRecord() {}

    public MedicalRecord(MedicalFolder folder, String type, String value) {
        this.folder     = folder;
        this.type       = type;
        this.value      = value;
        this.recordedAt = LocalDateTime.now();
    }

    // Getters and Setters
    public String getRecordId()                         { return recordId; }
    public void setRecordId(String recordId)            { this.recordId = recordId; }

    public MedicalFolder getFolder()                    { return folder; }
    public void setFolder(MedicalFolder folder)         { this.folder = folder; }

    public String getType()                             { return type; }
    public void setType(String type)                    { this.type = type; }

    public String getValue()                            { return value; }
    public void setValue(String value)                  { this.value = value; }

    public LocalDateTime getRecordedAt()                        { return recordedAt; }
    public void setRecordedAt(LocalDateTime recordedAt)         { this.recordedAt = recordedAt; }
}
