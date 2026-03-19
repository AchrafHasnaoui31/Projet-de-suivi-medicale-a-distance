package com.smarthealth.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;
import org.springframework.data.mongodb.core.mapping.DBRef;
import java.time.LocalDateTime;

@Document(collection = "messages")
public class Message {

    @Id
    private String messageId;

    @DBRef
    private User sender;

    @DBRef
    private User receiver;

    private String text;
    private LocalDateTime sentAt;
    private LocalDateTime receivedAt;

    // Constructors
    public Message() {}

    public Message(User sender, User receiver, String text) {
        this.sender     = sender;
        this.receiver   = receiver;
        this.text       = text;
        this.sentAt     = LocalDateTime.now();
    }

    // Getters and Setters
    public String getMessageId()                        { return messageId; }
    public void setMessageId(String messageId)          { this.messageId = messageId; }

    public User getSender()                             { return sender; }
    public void setSender(User sender)                  { this.sender = sender; }

    public User getReceiver()                           { return receiver; }
    public void setReceiver(User receiver)              { this.receiver = receiver; }

    public String getText()                             { return text; }
    public void setText(String text)                    { this.text = text; }

    public LocalDateTime getSentAt()                    { return sentAt; }
    public void setSentAt(LocalDateTime sentAt)         { this.sentAt = sentAt; }

    public LocalDateTime getReceivedAt()                        { return receivedAt; }
    public void setReceivedAt(LocalDateTime receivedAt)         { this.receivedAt = receivedAt; }
}
